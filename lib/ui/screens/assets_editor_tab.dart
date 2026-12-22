import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/engine/retro_audio_service.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/services/font_service.dart';
import 'package:pocket_forge/services/platform_bridge.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/widgets/sprite_preview.dart';

/// Asset Studio: Import PNG SpriteSheets / Tilesets / Audio (WAV/MP3/OGG) / Fonts (TTF/OTF),
/// Sync external files dropped into `<Project>/assets/`, Action-to-Frame Animation Mapper,
/// and built-in Quick Pixel Sprite Editor.
class AssetsEditorTab extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;

  const AssetsEditorTab({
    super.key,
    required this.controller,
    required this.strings,
  });

  @override
  State<AssetsEditorTab> createState() => _AssetsEditorTabState();
}

class _AssetsEditorTabState extends State<AssetsEditorTab> {
  final RetroAudioService _audioPreview = RetroAudioService();

  @override
  void dispose() {
    _audioPreview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final proj = widget.controller.project;
    if (proj == null) return const SizedBox.shrink();

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          // Folder sync & open bar
          Container(
            color: const Color(0xFF121626),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    proj.folderPath != null
                        ? '${proj.folderPath}/assets/'
                        : 'assets/',
                    style: const TextStyle(fontSize: 10, color: Colors.white54),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: () async {
                    final n = await widget.controller.syncCurrentProjectFolder();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${s.t('synced_assets')} (+$n)'),
                          duration: const Duration(milliseconds: 1400),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.sync, size: 15, color: Color(0xFF2CE8F5)),
                  label: Text(s.t('sync_folder'),
                      style: const TextStyle(fontSize: 11)),
                ),
                IconButton(
                  icon: const Icon(Icons.folder_open,
                      size: 17, color: Color(0xFFFEE761)),
                  tooltip: s.t('open_in_folder'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
                  onPressed: () async {
                    final dir =
                        await widget.controller.storage.ensureProjectFolders(proj);
                    final target = '${dir.path}/assets';
                    final ok = await PlatformBridge.openFolder(target);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Assets folder: $target')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          Container(
            color: const Color(0xFF171B2E),
            child: TabBar(
              isScrollable: false,
              labelStyle: const TextStyle(fontSize: 11),
              tabs: [
                Tab(icon: const Icon(Icons.animation, size: 17), text: s.t('sprites')),
                Tab(icon: const Icon(Icons.grid_view, size: 17), text: s.t('tilesets')),
                Tab(icon: const Icon(Icons.music_note, size: 17), text: s.t('audio')),
                Tab(icon: const Icon(Icons.font_download, size: 17), text: s.t('fonts')),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildSpritesView(context, proj, s),
                _buildTilesetsView(context, proj, s),
                _buildAudioView(context, proj, s),
                _buildFontsView(context, proj, s),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpritesView(BuildContext context, GameProject proj, AppStrings s) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _importPngSpriteSheet(context, proj),
              icon: const Icon(Icons.upload_file),
              label: Text(s.t('import_png_sprite')),
            ),
            OutlinedButton.icon(
              onPressed: () => _createNewPixelSprite(context, proj),
              icon: const Icon(Icons.brush),
              label: Text(s.t('new_pixel_sprite')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final spr in proj.sprites)
          Card(
            color: const Color(0xFF1C2138),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF121526),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SpriteFrameThumb(
                  sprite: spr,
                  cache: widget.controller.imageCache,
                  size: 42,
                ),
              ),
              title: Text(spr.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                '${spr.frameWidth}×${spr.frameHeight}px • ${spr.totalFrames} frames • ${spr.animations.length} actions${spr.isExternalPng ? ' • PNG' : ''}',
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openSpriteStudio(context, proj, spr),
            ),
          ),
      ],
    );
  }

  Widget _buildTilesetsView(BuildContext context, GameProject proj, AppStrings s) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilledButton.icon(
          onPressed: () => _importPngTileset(context, proj),
          icon: const Icon(Icons.upload_file),
          label: Text(s.t('import_png_tileset')),
        ),
        const SizedBox(height: 12),
        for (final ts in proj.tilesets)
          Card(
            color: const Color(0xFF1C2138),
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${ts.name} (${ts.tileSize}×${ts.tileSize}px • ${ts.tileCount} tiles)',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (ts.isExternalPng)
                        const Chip(
                          label: Text('PNG', style: TextStyle(fontSize: 10)),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: List.generate(
                      ts.tileCount.clamp(0, 48),
                      (i) => Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        child: TileThumb(
                          tileset: ts,
                          cache: widget.controller.imageCache,
                          tileIndex: i,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAudioView(BuildContext context, GameProject proj, AppStrings s) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilledButton.icon(
          onPressed: () => _importAudioFile(proj),
          icon: const Icon(Icons.audio_file),
          label: Text(s.t('import_audio')),
        ),
        const SizedBox(height: 12),
        for (final a in proj.audioAssets)
          Card(
            color: const Color(0xFF1C2138),
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              leading: Icon(
                a.kind == 'bgm' ? Icons.library_music : Icons.graphic_eq,
                color: a.isImported
                    ? const Color(0xFF2CE8F5)
                    : const Color(0xFFFEE761),
              ),
              title: Text(a.name),
              subtitle: Text(
                a.isImported
                    ? 'Imported (${a.mimeType ?? 'audio'})'
                    : 'Built-in 8-bit Synth (${a.builtinPreset})',
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.play_arrow, color: Color(0xFF63C74D)),
                    onPressed: () => _audioPreview.playSfx(a),
                  ),
                  if (a.isImported)
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      onPressed: () {
                        proj.audioAssets.removeWhere((x) => x.id == a.id);
                        widget.controller.markDirty();
                      },
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _importPngSpriteSheet(
    BuildContext context,
    GameProject proj,
  ) async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final decoded = await PixelImageCache.decodeBytesImage(bytes);
    if (decoded == null || !context.mounted) return;
    final imgW = decoded.width;
    final imgH = decoded.height;
    decoded.dispose();

    int fw = proj.tileSize;
    int fh = proj.tileSize;
    String name = picked.name.replaceAll(RegExp(r'\.[^.]+$'), '');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Text(widget.strings.t('import_png_sprite')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Image: ${imgW}×${imgH}px',
                  style: const TextStyle(color: Color(0xFF2CE8F5))),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: name,
                decoration: const InputDecoration(labelText: 'Sprite Name'),
                onChanged: (v) => name = v,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: '$fw',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Frame W'),
                      onChanged: (v) =>
                          setD(() => fw = (int.tryParse(v) ?? 16).clamp(4, imgW)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      initialValue: '$fh',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Frame H'),
                      onChanged: (v) =>
                          setD(() => fh = (int.tryParse(v) ?? 16).clamp(4, imgH)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Grid: ${(imgW ~/ fw).clamp(1, 256)} cols × ${(imgH ~/ fh).clamp(1, 256)} rows = ${((imgW ~/ fw).clamp(1, 256)) * ((imgH ~/ fh).clamp(1, 256))} frames',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(widget.strings.t('cancel'))),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(widget.strings.t('confirm'))),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    widget.controller.pushUndoSnapshot();
    final relPath = await widget.controller.storage.saveAssetFileToProject(
      proj,
      'sprites',
      picked.name,
      bytes,
    );
    final spr = SpriteAsset(
      id: 'spr_${DateTime.now().millisecondsSinceEpoch}',
      name: name.isEmpty ? 'Sprite PNG' : name,
      frameWidth: fw,
      frameHeight: fh,
      pngBase64: base64Encode(bytes),
      assetPath: relPath,
      imageWidth: imgW,
      imageHeight: imgH,
      animations: {
        'idle_down': SpriteAnimation(frames: [0], fps: 4),
      },
    );
    proj.sprites.add(spr);
    await widget.controller.refreshSpriteCache(spr);
    if (context.mounted) {
      await _openSpriteStudio(context, proj, spr);
    }
  }

  Future<void> _createNewPixelSprite(
    BuildContext context,
    GameProject proj,
  ) async {
    widget.controller.pushUndoSnapshot();
    final sz = proj.tileSize;
    final spr = SpriteAsset(
      id: 'spr_${DateTime.now().millisecondsSinceEpoch}',
      name: 'Sprite ${proj.sprites.length + 1}',
      frameWidth: sz,
      frameHeight: sz,
      pixelFrames: [List<int>.filled(sz * sz, -1)],
      animations: {
        'idle_down': SpriteAnimation(frames: [0], fps: 4),
      },
    );
    proj.sprites.add(spr);
    await widget.controller.refreshSpriteCache(spr);
    if (context.mounted) {
      await _openSpriteStudio(context, proj, spr);
    }
  }

  Future<void> _importPngTileset(BuildContext context, GameProject proj) async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final decoded = await PixelImageCache.decodeBytesImage(bytes);
    if (decoded == null) return;
    final imgW = decoded.width;
    final imgH = decoded.height;
    decoded.dispose();

    widget.controller.pushUndoSnapshot();
    final relPath = await widget.controller.storage.saveAssetFileToProject(
      proj,
      'tilesets',
      picked.name,
      bytes,
    );
    final ts = TilesetAsset(
      id: 'ts_${DateTime.now().millisecondsSinceEpoch}',
      name: picked.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
      tileSize: proj.tileSize,
      pngBase64: base64Encode(bytes),
      assetPath: relPath,
      imageWidth: imgW,
      imageHeight: imgH,
    );
    proj.tilesets.add(ts);
    await widget.controller.refreshTilesetCache(ts);
    final sc = widget.controller.currentScene;
    if (sc != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported tileset "${ts.name}" (${ts.tileCount} tiles)'),
          action: SnackBarAction(
            label: 'Use in Scene',
            onPressed: () {
              sc.tilesetId = ts.id;
              widget.controller.markDirty();
            },
          ),
        ),
      );
    }
  }

  Future<void> _importAudioFile(GameProject proj) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['wav', 'mp3', 'ogg', 'm4a'],
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final ext = picked.extension?.toLowerCase() ?? 'wav';
    final mime = switch (ext) {
      'mp3' => 'audio/mpeg',
      'ogg' => 'audio/ogg',
      'm4a' => 'audio/mp4',
      _ => 'audio/wav',
    };
    widget.controller.pushUndoSnapshot();
    final relPath = await widget.controller.storage.saveAssetFileToProject(
      proj,
      'audio',
      picked.name,
      bytes,
    );
    proj.audioAssets.add(AudioAsset(
      id: 'aud_${DateTime.now().millisecondsSinceEpoch}',
      name: picked.name,
      kind: bytes.length > 150000 ? 'bgm' : 'sfx',
      fileBase64: base64Encode(bytes),
      assetPath: relPath,
      mimeType: mime,
    ));
    widget.controller.markDirty();
  }

  Widget _buildFontsView(BuildContext context, GameProject proj, AppStrings s) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilledButton.icon(
          onPressed: () => _importFontFile(proj),
          icon: const Icon(Icons.font_download),
          label: Text(s.t('import_font')),
        ),
        const SizedBox(height: 12),
        for (final f in proj.fonts)
          Card(
            color: proj.defaultFontId == f.id
                ? const Color(0xFF212B4A)
                : const Color(0xFF1C2138),
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: proj.defaultFontId == f.id
                    ? const Color(0xFF2CE8F5)
                    : const Color(0xFF2E3656),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          f.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (proj.defaultFontId == f.id)
                        const Chip(
                          label: Text('DEFAULT', style: TextStyle(fontSize: 10)),
                          visualDensity: VisualDensity.compact,
                        )
                      else
                        TextButton(
                          onPressed: () {
                            proj.defaultFontId = f.id;
                            widget.controller.markDirty();
                          },
                          child: const Text('Use'),
                        ),
                      if (!f.isBuiltin)
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              size: 18, color: Colors.redAccent),
                          onPressed: () {
                            proj.fonts.remove(f);
                            if (proj.defaultFontId == f.id) {
                              proj.defaultFontId = 'font_unifont';
                            }
                            widget.controller.markDirty();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101320),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      s.t('font_preview_sample'),
                      style: TextStyle(
                        fontSize: 14,
                        fontFamily: f.familyName,
                        fontFamilyFallback: FontService.universalFallbacks,
                        color: const Color(0xFFFEE761),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _importFontFile(GameProject proj) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['ttf', 'otf'],
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final ext = (picked.extension ?? 'ttf').toLowerCase();
    final cleanName = picked.name.replaceAll(RegExp(r'\.(ttf|otf)$', caseSensitive: false), '');
    final id = 'font_${DateTime.now().millisecondsSinceEpoch}';
    final relPath = await widget.controller.storage.saveAssetFileToProject(
      proj,
      'fonts',
      picked.name,
      bytes,
    );
    final font = FontAsset(
      id: id,
      name: cleanName,
      familyName: 'CustomFont_$id',
      isBuiltin: false,
      assetPath: relPath,
      fileBase64: base64Encode(bytes),
      format: ext == 'otf' ? 'otf' : 'ttf',
    );
    await FontService.loadFont(font);
    widget.controller.pushUndoSnapshot();
    proj.fonts.add(font);
    proj.defaultFontId = font.id;
    widget.controller.markDirty();
  }

  Future<void> _openSpriteStudio(
    BuildContext context,
    GameProject proj,
    SpriteAsset sprite,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SpriteStudioScreen(
          controller: widget.controller,
          project: proj,
          sprite: sprite,
          strings: widget.strings,
        ),
      ),
    );
  }
}

/// Dedicated full-screen Sprite Studio:
/// 1) Action-to-Frame Animation Mapper (supports PNG SpriteSheets & Pixel Sprites)
/// 2) Quick Pixel Editor (for built-in pixel sprites)
class _SpriteStudioScreen extends StatefulWidget {
  final EditorController controller;
  final GameProject project;
  final SpriteAsset sprite;
  final AppStrings strings;

  const _SpriteStudioScreen({
    required this.controller,
    required this.project,
    required this.sprite,
    required this.strings,
  });

  @override
  State<_SpriteStudioScreen> createState() => _SpriteStudioScreenState();
}

class _SpriteStudioScreenState extends State<_SpriteStudioScreen> {
  String _selectedAction = 'idle_down';
  int _editFrameIndex = 0;
  int _selectedColorIndex = 6;
  bool _eraser = false;
  int _previewTick = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!widget.sprite.animations.containsKey(_selectedAction) &&
        widget.sprite.animations.isNotEmpty) {
      _selectedAction = widget.sprite.animations.keys.first;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (mounted) setState(() => _previewTick++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final spr = widget.sprite;
    final canPixelEdit = !spr.isExternalPng && spr.pixelFrames.isNotEmpty;

    return DefaultTabController(
      length: canPixelEdit ? 2 : 1,
      child: Scaffold(
        backgroundColor: const Color(0xFF101320),
        appBar: AppBar(
          backgroundColor: const Color(0xFF171B2E),
          title: Text(spr.name),
          bottom: TabBar(
            tabs: [
              Tab(icon: const Icon(Icons.movie_filter), text: s.t('anim_mapper')),
              if (canPixelEdit)
                Tab(icon: const Icon(Icons.brush), text: s.t('pixel_editor')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildAnimationMapper(s, spr),
            if (canPixelEdit) _buildPixelEditor(s, spr),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimationMapper(AppStrings s, SpriteAsset spr) {
    final allActions = <String>{
      ...StandardAnimationKeys.all,
      ...spr.animations.keys,
    }.toList();

    final anim = spr.animations[_selectedAction] ??
        SpriteAnimation(frames: [0], fps: 6, loop: true);
    final previewFrameIdx = anim.frames.isEmpty
        ? 0
        : anim.frames[_previewTick % anim.frames.length];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Live Animated Preview + Action Picker
        Card(
          color: const Color(0xFF1C2138),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E101A),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2CE8F5)),
                  ),
                  child: Center(
                    child: SpriteFrameThumb(
                      sprite: spr,
                      cache: widget.controller.imageCache,
                      frameIndex: previewFrameIdx,
                      flipX: anim.flipX,
                      size: 64,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedAction,
                        decoration: InputDecoration(
                          labelText: s.t('action_state'),
                          isDense: true,
                        ),
                        dropdownColor: const Color(0xFF1F253E),
                        items: allActions.map((key) {
                          final configured = spr.animations.containsKey(key);
                          return DropdownMenuItem(
                            value: key,
                            child: Text(configured ? '✓ $key' : key),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedAction = v);
                        },
                      ),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => _addCustomAction(spr),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(s.t('add_custom_action')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Frame Sequence for selected Action
        Card(
          color: const Color(0xFF1C2138),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Sequence (${_selectedAction}): ${anim.frames.length} frames',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFEE761)),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          spr.animations[_selectedAction] = SpriteAnimation(
                            frames: [],
                            fps: anim.fps,
                            loop: anim.loop,
                            flipX: anim.flipX,
                          );
                        });
                        widget.controller.markDirty();
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (int i = 0; i < anim.frames.length; i++)
                      InputChip(
                        avatar: SpriteFrameThumb(
                          sprite: spr,
                          cache: widget.controller.imageCache,
                          frameIndex: anim.frames[i],
                          flipX: anim.flipX,
                          size: 24,
                        ),
                        label: Text('#${anim.frames[i]}'),
                        onDeleted: () {
                          setState(() {
                            final next = List<int>.from(anim.frames)..removeAt(i);
                            spr.animations[_selectedAction] = SpriteAnimation(
                              frames: next,
                              fps: anim.fps,
                              loop: anim.loop,
                              flipX: anim.flipX,
                            );
                          });
                          widget.controller.markDirty();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('${s.t('fps')}: ${anim.fps.toStringAsFixed(0)}'),
                Slider(
                  value: anim.fps.clamp(1, 24),
                  min: 1,
                  max: 24,
                  divisions: 23,
                  onChanged: (v) {
                    setState(() {
                      spr.animations[_selectedAction] = SpriteAnimation(
                        frames: List<int>.from(anim.frames),
                        fps: v.roundToDouble(),
                        loop: anim.loop,
                        flipX: anim.flipX,
                      );
                    });
                    widget.controller.markDirty();
                  },
                ),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.t('loop'), style: const TextStyle(fontSize: 13)),
                        value: anim.loop,
                        onChanged: (v) {
                          setState(() {
                            spr.animations[_selectedAction] = SpriteAnimation(
                              frames: List<int>.from(anim.frames),
                              fps: anim.fps,
                              loop: v,
                              flipX: anim.flipX,
                            );
                          });
                          widget.controller.markDirty();
                        },
                      ),
                    ),
                    Expanded(
                      child: SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.t('flip_x'), style: const TextStyle(fontSize: 13)),
                        value: anim.flipX,
                        onChanged: (v) {
                          setState(() {
                            spr.animations[_selectedAction] = SpriteAnimation(
                              frames: List<int>.from(anim.frames),
                              fps: anim.fps,
                              loop: anim.loop,
                              flipX: v,
                            );
                          });
                          widget.controller.markDirty();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // All Sliced Spritesheet Frames — Tap to append!
        Text(
          s.t('select_frames_hint'),
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(spr.totalFrames, (fIdx) {
            return InkWell(
              onTap: () {
                setState(() {
                  final next = List<int>.from(anim.frames)..add(fIdx);
                  spr.animations[_selectedAction] = SpriteAnimation(
                    frames: next,
                    fps: anim.fps,
                    loop: anim.loop,
                    flipX: anim.flipX,
                  );
                });
                widget.controller.markDirty();
              },
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C2138),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: anim.frames.contains(fIdx)
                        ? const Color(0xFF2CE8F5)
                        : const Color(0xFF343D5E),
                    width: anim.frames.contains(fIdx) ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpriteFrameThumb(
                      sprite: spr,
                      cache: widget.controller.imageCache,
                      frameIndex: fIdx,
                      size: 46,
                    ),
                    Text('#$fIdx',
                        style: const TextStyle(fontSize: 10, color: Colors.white70)),
                  ],
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildPixelEditor(AppStrings s, SpriteAsset spr) {
    _editFrameIndex = _editFrameIndex.clamp(0, spr.pixelFrames.length - 1);
    final frame = spr.pixelFrames[_editFrameIndex];
    final fw = spr.frameWidth;
    final fh = spr.frameHeight;

    void paintPixel(Offset localPos, double boardSize) {
      final px = (localPos.dx / (boardSize / fw)).floor();
      final py = (localPos.dy / (boardSize / fh)).floor();
      if (px < 0 || py < 0 || px >= fw || py >= fh) return;
      final val = _eraser ? -1 : _selectedColorIndex;
      if (frame[py * fw + px] != val) {
        setState(() => frame[py * fw + px] = val);
        widget.controller.refreshSpriteCache(spr);
      }
    }

    return Column(
      children: [
        // Frame strip
        Container(
          color: const Color(0xFF161A2D),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(spr.pixelFrames.length, (i) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('#$i'),
                          selected: _editFrameIndex == i,
                          onSelected: (_) => setState(() => _editFrameIndex = i),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                tooltip: s.t('dup_frame'),
                onPressed: () {
                  setState(() {
                    spr.pixelFrames.add(List<int>.from(frame));
                    _editFrameIndex = spr.pixelFrames.length - 1;
                  });
                  widget.controller.refreshSpriteCache(spr);
                },
              ),
              IconButton(
                icon: const Icon(Icons.add_box_outlined, size: 20),
                tooltip: s.t('add_frame'),
                onPressed: () {
                  setState(() {
                    spr.pixelFrames.add(List<int>.filled(fw * fh, -1));
                    _editFrameIndex = spr.pixelFrames.length - 1;
                  });
                  widget.controller.refreshSpriteCache(spr);
                },
              ),
            ],
          ),
        ),
        // Pixel Canvas
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (_, c) {
                final board = (c.maxWidth < c.maxHeight ? c.maxWidth : c.maxHeight) - 24;
                final size = board.clamp(160.0, 340.0);
                return GestureDetector(
                  onTapDown: (d) => paintPixel(d.localPosition, size),
                  onPanUpdate: (d) => paintPixel(d.localPosition, size),
                  child: CustomPaint(
                    size: Size(size, size),
                    painter: _PixelGridPainter(
                      pixels: frame,
                      w: fw,
                      h: fh,
                      palette: widget.project.palette,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // 32-Color Palette + Eraser
        Container(
          color: const Color(0xFF161A2D),
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.brush, size: 15),
                    label: const Text('Draw'),
                    selected: !_eraser,
                    onSelected: (_) => setState(() => _eraser = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    avatar: const Icon(Icons.cleaning_services, size: 15),
                    label: const Text('Eraser'),
                    selected: _eraser,
                    onSelected: (_) => setState(() => _eraser = true),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: List.generate(widget.project.palette.length, (i) {
                  final sel = !_eraser && _selectedColorIndex == i;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _eraser = false;
                      _selectedColorIndex = i;
                    }),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: RetroPalette.colorAt(widget.project.palette, i),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: sel ? Colors.white : Colors.black45,
                          width: sel ? 2.5 : 1,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _addCustomAction(SpriteAsset spr) async {
    String customKey = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF171B2E),
        title: Text(widget.strings.t('add_custom_action')),
        content: TextField(
          decoration: const InputDecoration(hintText: 'e.g. dash, climb, dance'),
          onChanged: (v) => customKey = v.trim(),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(widget.strings.t('cancel'))),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(widget.strings.t('add'))),
        ],
      ),
    );
    if (ok == true && customKey.isNotEmpty) {
      setState(() {
        spr.animations.putIfAbsent(customKey, () => SpriteAnimation(frames: [0]));
        _selectedAction = customKey;
      });
      widget.controller.markDirty();
    }
  }
}

class _PixelGridPainter extends CustomPainter {
  final List<int> pixels;
  final int w;
  final int h;
  final List<int> palette;

  _PixelGridPainter({
    required this.pixels,
    required this.w,
    required this.h,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / w;
    final ch = size.height / h;
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final rect = Rect.fromLTWH(x * cw, y * ch, cw, ch);
        // Checkerboard background for transparency
        canvas.drawRect(
          rect,
          Paint()
            ..color = (x + y) % 2 == 0
                ? const Color(0xFF20253B)
                : const Color(0xFF181C2E),
        );
        final ci = pixels[y * w + x];
        if (ci >= 0) {
          canvas.drawRect(rect, Paint()..color = RetroPalette.colorAt(palette, ci));
        }
        canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.5
            ..color = Colors.white.withValues(alpha: 0.14),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelGridPainter old) => true;
}
