import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:pocket_forge/data/demo_projects.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/scene_preset.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/services/html_exporter.dart';
import 'package:pocket_forge/services/platform_bridge.dart';
import 'package:share_plus/share_plus.dart';

/// Folder-based Project Storage:
/// Each project lives in its own folder `<Root>/<slug>/` containing:
///   project.json, project.json.bak, assets/sprites/, assets/tilesets/,
///   assets/backgrounds/, assets/audio/, assets/fonts/
///
/// On Android with All Files permission granted, `<Root>` is `/storage/emulated/0/PocketForge`
/// so external apps (Pixel Studio, Aseprite, ZArchiver, Files) can drop assets directly into `assets/`
/// and projects survive app updates or reinstalls!
class ProjectStorage {
  static const String publicAndroidRoot = '/storage/emulated/0/PocketForge';

  final Future<Directory> Function()? _baseDirProvider;

  ProjectStorage({Future<Directory> Function()? baseDirProvider})
      : _baseDirProvider = baseDirProvider;

  bool _usingPublicStorage = false;
  bool get usingPublicStorage => _usingPublicStorage;

  Future<Directory> resolveRootDir() async {
    if (_baseDirProvider != null) {
      final base = await _baseDirProvider();
      final dir = Directory('${base.path}/PocketForge');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    }

    if (Platform.isAndroid && await PlatformBridge.hasAllFilesPermission()) {
      try {
        final pub = Directory(publicAndroidRoot);
        if (!await pub.exists()) await pub.create(recursive: true);
        _usingPublicStorage = true;
        return pub;
      } catch (_) {
        _usingPublicStorage = false;
      }
    }

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/PocketForge');
    if (!await dir.exists()) await dir.create(recursive: true);
    _usingPublicStorage = false;
    return dir;
  }

  Future<Directory> _exportsDir() async {
    final root = await resolveRootDir();
    final dir = Directory('${root.path}/_exports');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Ensures the folder structure (`assets/sprites`, `tilesets`, `backgrounds`, `audio`, `fonts`) exists.
  Future<Directory> ensureProjectFolders(GameProject project) async {
    final root = await resolveRootDir();
    final folderPath = project.folderPath ?? '${root.path}/${_safeSlug(project.id)}';
    final projDir = Directory(folderPath);
    if (!await projDir.exists()) await projDir.create(recursive: true);

    for (final sub in [
      'assets/sprites',
      'assets/tilesets',
      'assets/backgrounds',
      'assets/audio',
      'assets/fonts',
    ]) {
      final d = Directory('${projDir.path}/$sub');
      if (!await d.exists()) await d.create(recursive: true);
    }

    project.folderPath = projDir.path;
    return projDir;
  }

  /// Migrates any legacy v0.1 flat JSON files (`pocket_forge/projects/*.json`) into v0.2 project folders.
  Future<void> _migrateLegacyFlatProjects(Directory root) async {
    if (_baseDirProvider == null) {
      try {
        final docs = await getApplicationDocumentsDirectory();
        final legacyDir = Directory('${docs.path}/pocket_forge/projects');
        if (await legacyDir.exists()) {
          for (final file in legacyDir.listSync().whereType<File>()) {
            if (!file.path.endsWith('.json')) continue;
            try {
              final raw = await file.readAsString();
              final proj = GameProject.fromJsonString(raw);
              final targetDir = Directory('${root.path}/${_safeSlug(proj.id)}');
              final targetJson = File('${targetDir.path}/project.json');
              if (!await targetJson.exists()) {
                proj.folderPath = targetDir.path;
                await saveProject(proj);
              }
            } catch (_) {}
          }
        }
      } catch (_) {}
    }
  }

  Future<List<GameProject>> loadAllProjects() async {
    final root = await resolveRootDir();
    await _migrateLegacyFlatProjects(root);

    final projects = <GameProject>[];
    for (final entity in root.listSync()) {
      if (entity is Directory && !entity.path.endsWith('_exports')) {
        final jsonFile = File('${entity.path}/project.json');
        if (await jsonFile.exists()) {
          try {
            final raw = await jsonFile.readAsString();
            final rawMap = jsonDecode(raw) as Map<String, dynamic>;
            final oldVer = (rawMap['version'] as num?)?.toInt() ?? 1;
            // Create safety backup before schema upgrade migration!
            if (oldVer < GameProject.currentSchemaVersion) {
              final bakFile = File('${entity.path}/project.json.v$oldVer.bak');
              if (!await bakFile.exists()) {
                await bakFile.writeAsString(raw);
              }
            }
            final proj = GameProject.fromJson(rawMap);
            proj.folderPath = entity.path;
            projects.add(proj);
          } catch (_) {
            // Skip corrupt folders gracefully.
          }
        }
      }
    }

    if (projects.isEmpty) {
      final demo = DemoProjects.createStarterDemo();
      await saveProject(demo);
      projects.add(demo);
    }

    projects.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return projects;
  }

  Future<void> saveProject(GameProject project) async {
    project.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
    final dir = await ensureProjectFolders(project);
    final file = File('${dir.path}/project.json');
    if (await file.exists()) {
      try {
        await file.copy('${dir.path}/project.json.bak');
      } catch (_) {}
    }
    await file.writeAsString(project.toPrettyJson());
  }

  Future<void> deleteProject(GameProject project) async {
    final folderPath = project.folderPath;
    if (folderPath != null) {
      final dir = Directory(folderPath);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
        return;
      }
    }
    final root = await resolveRootDir();
    final fallback = Directory('${root.path}/${_safeSlug(project.id)}');
    if (await fallback.exists()) {
      await fallback.delete(recursive: true);
    }
  }

  /// Copies an imported asset file into the project's `assets/<subFolder>/` directory
  /// and returns its relative path (e.g. `assets/sprites/hero.png`).
  Future<String> saveAssetFileToProject(
    GameProject project,
    String subFolder,
    String fileName,
    Uint8List bytes,
  ) async {
    final dir = await ensureProjectFolders(project);
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._\-]'), '_');
    final relPath = 'assets/$subFolder/$safeName';
    final outFile = File('${dir.path}/$relPath');
    await outFile.writeAsBytes(bytes);
    return relPath;
  }

  /// Scans `<projectFolder>/assets/` (sprites, tilesets, backgrounds, audio, fonts)
  /// and automatically imports any files added externally via File Manager / Pixel Studio / Aseprite!
  /// Returns the number of newly added or updated external assets.
  Future<int> syncFolderAssets(
    GameProject project, {
    bool decodeImages = true,
  }) async {
    final dir = await ensureProjectFolders(project);
    int syncedCount = 0;

    // 1. Sprites (assets/sprites/*.png)
    final spritesDir = Directory('${dir.path}/assets/sprites');
    if (await spritesDir.exists()) {
      for (final file in spritesDir.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (!name.toLowerCase().endsWith('.png')) continue;
        final rel = 'assets/sprites/$name';
        final bytes = await file.readAsBytes();
        final b64 = base64Encode(bytes);
        int imgW = project.tileSize;
        int imgH = project.tileSize;
        if (decodeImages) {
          final img = await PixelImageCache.decodeBytesImage(bytes);
          if (img != null) {
            imgW = img.width;
            imgH = img.height;
            img.dispose();
          }
        }
        final existing = project.sprites.where((s) => s.assetPath == rel).toList();
        if (existing.isEmpty) {
          project.sprites.add(SpriteAsset(
            id: 'spr_ext_${_safeSlug(name)}_${DateTime.now().microsecondsSinceEpoch % 10000}',
            name: name.replaceAll(RegExp(r'\.png$', caseSensitive: false), ''),
            frameWidth: project.tileSize.clamp(4, imgW),
            frameHeight: project.tileSize.clamp(4, imgH),
            pngBase64: b64,
            assetPath: rel,
            imageWidth: imgW,
            imageHeight: imgH,
          ));
          syncedCount++;
        } else if (existing.first.pngBase64 != b64) {
          existing.first.pngBase64 = b64;
          existing.first.imageWidth = imgW;
          existing.first.imageHeight = imgH;
          syncedCount++;
        }
      }
    }

    // 2. Tilesets (assets/tilesets/*.png)
    final tilesetsDir = Directory('${dir.path}/assets/tilesets');
    if (await tilesetsDir.exists()) {
      for (final file in tilesetsDir.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (!name.toLowerCase().endsWith('.png')) continue;
        final rel = 'assets/tilesets/$name';
        final bytes = await file.readAsBytes();
        final b64 = base64Encode(bytes);
        int imgW = project.tileSize;
        int imgH = project.tileSize;
        if (decodeImages) {
          final img = await PixelImageCache.decodeBytesImage(bytes);
          if (img != null) {
            imgW = img.width;
            imgH = img.height;
            img.dispose();
          }
        }
        final existing = project.tilesets.where((t) => t.assetPath == rel).toList();
        if (existing.isEmpty) {
          project.tilesets.add(TilesetAsset(
            id: 'ts_ext_${_safeSlug(name)}_${DateTime.now().microsecondsSinceEpoch % 10000}',
            name: name.replaceAll(RegExp(r'\.png$', caseSensitive: false), ''),
            tileSize: project.tileSize,
            pngBase64: b64,
            assetPath: rel,
            imageWidth: imgW,
            imageHeight: imgH,
          ));
          syncedCount++;
        } else if (existing.first.pngBase64 != b64) {
          existing.first.pngBase64 = b64;
          existing.first.imageWidth = imgW;
          existing.first.imageHeight = imgH;
          syncedCount++;
        }
      }
    }

    // 3. Backgrounds (assets/backgrounds/*.png) — sync into parallax layers referencing assetPath
    final bgDir = Directory('${dir.path}/assets/backgrounds');
    if (await bgDir.exists()) {
      for (final file in bgDir.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (!name.toLowerCase().endsWith('.png')) continue;
        final rel = 'assets/backgrounds/$name';
        final b64 = base64Encode(await file.readAsBytes());
        for (final sc in project.scenes) {
          for (final l in sc.layers) {
            if (l.type == SceneLayerType.parallaxBg && l.assetPath == rel && l.pngBase64 != b64) {
              l.pngBase64 = b64;
              syncedCount++;
            }
          }
        }
      }
    }

    // 4. Audio (assets/audio/*.wav|mp3|ogg|m4a)
    final audioDir = Directory('${dir.path}/assets/audio');
    if (await audioDir.exists()) {
      for (final file in audioDir.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        final lower = name.toLowerCase();
        if (!lower.endsWith('.wav') &&
            !lower.endsWith('.mp3') &&
            !lower.endsWith('.ogg') &&
            !lower.endsWith('.m4a')) {
          continue;
        }
        final rel = 'assets/audio/$name';
        final bytes = await file.readAsBytes();
        final b64 = base64Encode(bytes);
        final mime = lower.endsWith('.mp3')
            ? 'audio/mpeg'
            : (lower.endsWith('.ogg')
                ? 'audio/ogg'
                : (lower.endsWith('.m4a') ? 'audio/mp4' : 'audio/wav'));
        final existing = project.audioAssets.where((a) => a.assetPath == rel).toList();
        if (existing.isEmpty) {
          project.audioAssets.add(AudioAsset(
            id: 'aud_ext_${_safeSlug(name)}_${DateTime.now().microsecondsSinceEpoch % 10000}',
            name: name,
            kind: bytes.length > 150000 ? 'bgm' : 'sfx',
            fileBase64: b64,
            assetPath: rel,
            mimeType: mime,
          ));
          syncedCount++;
        } else if (existing.first.fileBase64 != b64) {
          existing.first.fileBase64 = b64;
          syncedCount++;
        }
      }
    }

    // 5. Fonts (assets/fonts/*.ttf|otf)
    final fontsDir = Directory('${dir.path}/assets/fonts');
    if (await fontsDir.exists()) {
      for (final file in fontsDir.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        final lower = name.toLowerCase();
        if (!lower.endsWith('.ttf') && !lower.endsWith('.otf')) continue;
        final rel = 'assets/fonts/$name';
        final b64 = base64Encode(await file.readAsBytes());
        final existing = project.fonts.where((f) => f.assetPath == rel).toList();
        if (existing.isEmpty) {
          final clean = name.replaceAll(RegExp(r'\.(ttf|otf)$', caseSensitive: false), '');
          final id = 'font_ext_${_safeSlug(clean)}_${DateTime.now().microsecondsSinceEpoch % 10000}';
          project.fonts.add(FontAsset(
            id: id,
            name: clean,
            familyName: 'CustomFont_$id',
            isBuiltin: false,
            assetPath: rel,
            fileBase64: b64,
            format: lower.endsWith('.otf') ? 'otf' : 'ttf',
          ));
          syncedCount++;
        } else if (existing.first.fileBase64 != b64) {
          existing.first.fileBase64 = b64;
          syncedCount++;
        }
      }
    }

    if (syncedCount > 0) {
      await saveProject(project);
    }
    return syncedCount;
  }

  /// Creates a timestamped backup inside `<projectFolder>/backups/` (keeping latest 15 backups).
  Future<File> createBackupSnapshot(GameProject project) async {
    final dir = await ensureProjectFolders(project);
    final backupsDir = Directory('${dir.path}/backups');
    if (!await backupsDir.exists()) await backupsDir.create(recursive: true);

    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}_${now.millisecond.toString().padLeft(3, '0')}';
    final file = File('${backupsDir.path}/backup_$stamp.json');
    await file.writeAsString(project.toPrettyJson());

    // Trim oldest backups beyond 15 snapshots
    final all = backupsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    if (all.length > 15) {
      for (final old in all.sublist(15)) {
        try {
          await old.delete();
        } catch (_) {}
      }
    }
    return file;
  }

  Future<List<ProjectBackupInfo>> listBackups(GameProject project) async {
    final dir = await ensureProjectFolders(project);
    final backupsDir = Directory('${dir.path}/backups');
    if (!await backupsDir.exists()) return [];
    final files = backupsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));

    final result = <ProjectBackupInfo>[];
    for (final f in files) {
      final stat = await f.stat();
      result.add(ProjectBackupInfo(
        fileName: f.uri.pathSegments.last,
        path: f.path,
        modifiedAt: stat.modified,
        sizeBytes: stat.size,
      ));
    }
    return result;
  }

  Future<GameProject?> loadBackup(
    ProjectBackupInfo backup, {
    String? folderPath,
  }) async {
    try {
      final raw = await File(backup.path).readAsString();
      final proj = GameProject.fromJsonString(raw);
      proj.folderPath = folderPath;
      return proj;
    } catch (_) {
      return null;
    }
  }

  /// Loads user-saved custom Scene size presets from `<Root>/_scene_presets.json`.
  Future<List<SceneSizePreset>> loadCustomScenePresets() async {
    try {
      final root = await resolveRootDir();
      final file = File('${root.path}/_scene_presets.json');
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SceneSizePreset.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCustomScenePresets(List<SceneSizePreset> presets) async {
    final root = await resolveRootDir();
    final file = File('${root.path}/_scene_presets.json');
    final data = presets.where((p) => !p.isBuiltin).map((p) => p.toJson()).toList();
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  }

  Future<File> exportHtmlFile(GameProject project) async {
    final dir = await _exportsDir();
    final slug = _safeSlug(project.name.isEmpty ? project.id : project.name);
    final file = File('${dir.path}/$slug.html');
    final html = HtmlExporter.generateStandaloneHtml(project);
    await file.writeAsString(html);
    return file;
  }

  Future<File> exportJsonFile(GameProject project) async {
    final dir = await _exportsDir();
    final slug = _safeSlug(project.name.isEmpty ? project.id : project.name);
    final file = File('${dir.path}/$slug.pocketforge.json');
    await file.writeAsString(project.toPrettyJson());
    return file;
  }

  Future<void> shareFile(File file, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject ?? 'PocketForge Studio Export',
      ),
    );
  }

  static String _safeSlug(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_\-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return cleaned.isEmpty ? 'game' : cleaned;
  }
}

class ProjectBackupInfo {
  final String fileName;
  final String path;
  final DateTime modifiedAt;
  final int sizeBytes;

  const ProjectBackupInfo({
    required this.fileName,
    required this.path,
    required this.modifiedAt,
    required this.sizeBytes,
  });
}
