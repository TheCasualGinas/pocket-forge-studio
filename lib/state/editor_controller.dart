import 'package:flutter/foundation.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/services/project_storage.dart';

/// Holds active editing state, current project, selected scene/entity, undo history, and image cache.
class EditorController extends ChangeNotifier {
  final ProjectStorage storage;
  final PixelImageCache imageCache = PixelImageCache();
  final bool enableImageCache;

  List<GameProject> projects = [];
  GameProject? _project;
  String? _selectedSceneId;
  String? _selectedActorId;
  String? _selectedTriggerId;
  final List<String> _undoStack = [];
  bool isLoading = true;

  EditorController({
    required this.storage,
    this.enableImageCache = true,
  });

  GameProject? get project => _project;

  GameScene? get currentScene {
    final p = _project;
    if (p == null || p.scenes.isEmpty) return null;
    if (_selectedSceneId != null) {
      for (final s in p.scenes) {
        if (s.id == _selectedSceneId) return s;
      }
    }
    _selectedSceneId = p.scenes.first.id;
    return p.scenes.first;
  }

  String? get selectedActorId => _selectedActorId;
  String? get selectedTriggerId => _selectedTriggerId;
  bool get canUndo => _undoStack.isNotEmpty;

  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();
    projects = await storage.loadAllProjects();
    if (projects.isNotEmpty) {
      await openProject(projects.first);
    }
    isLoading = false;
    notifyListeners();
  }

  Future<void> openProject(GameProject proj) async {
    _project = proj;
    _selectedSceneId = proj.startSceneId;
    _selectedActorId = null;
    _selectedTriggerId = null;
    _undoStack.clear();
    if (enableImageCache) {
      await imageCache.rebuildForProject(proj);
    }
    notifyListeners();
  }

  Future<void> createAndOpenProject(GameProject proj) async {
    await storage.saveProject(proj);
    projects = [proj, ...projects.where((p) => p.id != proj.id)];
    await openProject(proj);
  }

  Future<void> deleteProject(String projectId) async {
    await storage.deleteProject(projectId);
    projects.removeWhere((p) => p.id == projectId);
    if (_project?.id == projectId) {
      if (projects.isEmpty) {
        projects = await storage.loadAllProjects();
      }
      await openProject(projects.first);
    } else {
      notifyListeners();
    }
  }

  void pushUndoSnapshot() {
    final p = _project;
    if (p == null) return;
    _undoStack.add(p.toPrettyJson());
    if (_undoStack.length > 20) {
      _undoStack.removeAt(0);
    }
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) return;
    final raw = _undoStack.removeLast();
    final restored = GameProject.fromJsonString(raw);
    _project = restored;
    final idx = projects.indexWhere((p) => p.id == restored.id);
    if (idx >= 0) projects[idx] = restored;
    await imageCache.rebuildForProject(restored);
    notifyListeners();
  }

  void selectScene(String sceneId) {
    _selectedSceneId = sceneId;
    _selectedActorId = null;
    _selectedTriggerId = null;
    notifyListeners();
  }

  void selectActor(String? actorId) {
    _selectedActorId = actorId;
    if (actorId != null) _selectedTriggerId = null;
    notifyListeners();
  }

  void selectTrigger(String? triggerId) {
    _selectedTriggerId = triggerId;
    if (triggerId != null) _selectedActorId = null;
    notifyListeners();
  }

  void markDirty() {
    final p = _project;
    if (p != null) {
      p.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
      final idx = projects.indexWhere((o) => o.id == p.id);
      if (idx >= 0) projects[idx] = p;
    }
    notifyListeners();
  }

  Future<void> saveCurrentProject() async {
    final p = _project;
    if (p == null) return;
    await storage.saveProject(p);
    notifyListeners();
  }

  Future<void> refreshSpriteCache(SpriteAsset sprite) async {
    final p = _project;
    if (p == null) return;
    await imageCache.refreshSprite(sprite, p.palette);
    markDirty();
  }

  Future<void> refreshTilesetCache(TilesetAsset tileset) async {
    final p = _project;
    if (p == null) return;
    await imageCache.refreshTileset(tileset, p.palette);
    markDirty();
  }

  Future<void> refreshSceneBackground(GameScene scene) async {
    await imageCache.refreshBackground(scene.id, scene.backgroundPngBase64);
    markDirty();
  }

  @override
  void dispose() {
    imageCache.clear();
    super.dispose();
  }
}
