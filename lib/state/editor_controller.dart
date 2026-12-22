import 'package:flutter/foundation.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/services/font_service.dart';
import 'package:pocket_forge/services/project_storage.dart';

/// Holds active editing state, project list, active scene/layer/entity selection, undo stack, and asset caches.
class EditorController extends ChangeNotifier {
  final ProjectStorage storage;
  final PixelImageCache imageCache = PixelImageCache();
  final bool enableImageCache;

  List<GameProject> projects = [];
  GameProject? _project;
  String? _selectedSceneId;
  String? _selectedLayerId;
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

  SceneLayer? get currentLayer {
    final sc = currentScene;
    if (sc == null || sc.layers.isEmpty) return null;
    if (_selectedLayerId != null) {
      final found = sc.findLayer(_selectedLayerId!);
      if (found != null) return found;
    }
    final fallback = sc.primaryTileLayer ?? sc.layers.first;
    _selectedLayerId = fallback.id;
    return fallback;
  }

  String? get selectedActorId => _selectedActorId;
  String? get selectedTriggerId => _selectedTriggerId;
  bool get canUndo => _undoStack.isNotEmpty;

  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();
    projects = await storage.loadAllProjects();
    if (projects.isNotEmpty && _project == null) {
      await openProject(projects.first);
    }
    isLoading = false;
    notifyListeners();
  }

  Future<void> reloadProjectList() async {
    projects = await storage.loadAllProjects();
    notifyListeners();
  }

  Future<void> openProject(GameProject proj) async {
    _project = proj;
    _selectedSceneId = proj.startSceneId;
    _selectedLayerId = null;
    _selectedActorId = null;
    _selectedTriggerId = null;
    _undoStack.clear();

    await storage.syncFolderAssets(proj, decodeImages: enableImageCache);
    if (enableImageCache) {
      await FontService.loadProjectFonts(proj);
      await imageCache.rebuildForProject(proj);
    }
    notifyListeners();
  }

  Future<int> syncCurrentProjectFolder() async {
    final p = _project;
    if (p == null) return 0;
    final count = await storage.syncFolderAssets(p, decodeImages: enableImageCache);
    if (enableImageCache) {
      await FontService.loadProjectFonts(p);
      await imageCache.rebuildForProject(p);
    }
    notifyListeners();
    return count;
  }

  Future<void> createAndOpenProject(GameProject proj) async {
    await storage.saveProject(proj);
    projects = [proj, ...projects.where((p) => p.id != proj.id)];
    await openProject(proj);
  }

  Future<void> deleteProject(String projectId) async {
    final matches = projects.where((p) => p.id == projectId).toList();
    if (matches.isNotEmpty) {
      await storage.deleteProject(matches.first);
    }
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
    final prevFolder = _project?.folderPath;
    final restored = GameProject.fromJsonString(raw)..folderPath = prevFolder;
    _project = restored;
    final idx = projects.indexWhere((p) => p.id == restored.id);
    if (idx >= 0) projects[idx] = restored;
    if (enableImageCache) {
      await imageCache.rebuildForProject(restored);
    }
    notifyListeners();
  }

  void selectScene(String sceneId) {
    _selectedSceneId = sceneId;
    _selectedLayerId = null;
    _selectedActorId = null;
    _selectedTriggerId = null;
    notifyListeners();
  }

  void selectLayer(String? layerId) {
    _selectedLayerId = layerId;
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
    if (enableImageCache) {
      await imageCache.refreshSprite(sprite, p.palette);
    }
    markDirty();
  }

  Future<void> refreshTilesetCache(TilesetAsset tileset) async {
    final p = _project;
    if (p == null) return;
    if (enableImageCache) {
      await imageCache.refreshTileset(tileset, p.palette);
    }
    markDirty();
  }

  Future<void> refreshSceneBackground(GameScene scene) async {
    if (enableImageCache) {
      await imageCache.refreshBackground(scene.id, scene.backgroundPngBase64);
    }
    markDirty();
  }

  Future<void> refreshLayerImage(GameScene scene, SceneLayer layer) async {
    if (enableImageCache) {
      await imageCache.refreshLayerImage(scene.id, layer.id, layer.pngBase64);
    }
    markDirty();
  }

  @override
  void dispose() {
    imageCache.clear();
    super.dispose();
  }
}
