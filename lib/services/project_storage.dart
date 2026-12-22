import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pocket_forge/data/demo_projects.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/services/html_exporter.dart';
import 'package:share_plus/share_plus.dart';

/// Persists GameProject JSON files locally and exports standalone HTML/JSON files.
class ProjectStorage {
  final Future<Directory> Function()? _baseDirProvider;

  ProjectStorage({Future<Directory> Function()? baseDirProvider})
      : _baseDirProvider = baseDirProvider;

  Future<Directory> _projectsDir() async {
    final base = _baseDirProvider != null
        ? await _baseDirProvider()
        : await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/pocket_forge/projects');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> _exportsDir() async {
    final base = _baseDirProvider != null
        ? await _baseDirProvider()
        : await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/pocket_forge/exports');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<GameProject>> loadAllProjects() async {
    final dir = await _projectsDir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();

    final projects = <GameProject>[];
    for (final file in files) {
      try {
        final raw = await file.readAsString();
        projects.add(GameProject.fromJsonString(raw));
      } catch (_) {
        // Skip corrupt files gracefully.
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
    final dir = await _projectsDir();
    final file = File('${dir.path}/${_safeSlug(project.id)}.json');
    await file.writeAsString(project.toPrettyJson());
  }

  Future<void> deleteProject(String projectId) async {
    final dir = await _projectsDir();
    final file = File('${dir.path}/${_safeSlug(projectId)}.json');
    if (await file.exists()) {
      await file.delete();
    }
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
