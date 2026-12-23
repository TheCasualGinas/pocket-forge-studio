import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/scene_preset.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/services/font_service.dart';
import 'package:pocket_forge/services/project_storage.dart';

/// Holds active editing state, debounced Auto-Save, rolling Backups,
/// Undo/Redo history (up to 40 steps), custom Scene Presets, and asset caches.
class EditorController extends ChangeNotifier {
  final ProjectStorage storage;
  final PixelImageCache imageCache = PixelImageCache();
  final bool enableImageCache;
  final bool enableAutoSave;

  List<GameProject> projects = [];
  List<SceneSizePreset> customPresets = [];
  GameProject? _project;
  String? _selectedSceneId;
  String? _selectedLayerId;
  String? _selectedActorId;
  String? _selectedTriggerId;

  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  Timer? _autoSaveTimer;
  bool isSaving = false;
  DateTime? lastSavedAt;
  DateTime? _lastBackupAt;
  bool isLoading = true;

  EditorController({
    required this.storage,
    this.enableImageCache = true,
    this.enableAutoSave = true,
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
  bool get canRedo => _redoStack.isNotEmpty;

  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();
    projects = await storage.loadAllProjects();
    customPresets = await storage.loadCustomScenePresets();
    if (projects.isNotEmpty && _project == null) {
      await openProject(projects.first);
    }
    isLoading = false;
    notifyListeners();
  }

  Future<void> reloadProjectList() async {
    projects = await storage.loadAllProjects();
    customPresets = await storage.loadCustomScenePresets();
    notifyListeners();
  }

  Future<void> saveCustomPreset(SceneSizePreset preset) async {
    customPresets = [...customPresets.where((p) => p.id != preset.id), preset];
    await storage.saveCustomScenePresets(customPresets);
    notifyListeners();
  }

  Future<void> deleteCustomPreset(String presetId) async {
    customPresets = customPresets.where((p) => p.id != presetId).toList();
    await storage.saveCustomScenePresets(customPresets);
    notifyListeners();
  }

  Future<void> openProject(GameProject proj) async {
    _autoSaveTimer?.cancel();
    _project = proj;
    _selectedSceneId = proj.startSceneId;
    _selectedLayerId = null;
    _selectedActorId = null;
    _selectedTriggerId = null;
    _undoStack.clear();
    _redoStack.clear();
    _lastBackupAt = null;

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
    _redoStack.clear();
    if (_undoStack.length > 40) {
      _undoStack.removeAt(0);
    }
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty || _project == null) return;
    _redoStack.add(_project!.toPrettyJson());
    final raw = _undoStack.removeLast();
    await _restoreSnapshotJson(raw);
  }

  Future<void> redo() async {
    if (_redoStack.isEmpty || _project == null) return;
    _undoStack.add(_project!.toPrettyJson());
    final raw = _redoStack.removeLast();
    await _restoreSnapshotJson(raw);
  }

  Future<void> _restoreSnapshotJson(String raw) async {
    final prevFolder = _project?.folderPath;
    final restored = GameProject.fromJsonString(raw)..folderPath = prevFolder;
    _project = restored;
    final idx = projects.indexWhere((p) => p.id == restored.id);
    if (idx >= 0) projects[idx] = restored;
    if (enableImageCache) {
      await imageCache.rebuildForProject(restored);
    }
    _scheduleAutoSave();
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

  /// Marks the active project modified and triggers debounced Auto-Save + periodic Backup!
  void markDirty() {
    final p = _project;
    if (p != null) {
      p.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
      final idx = projects.indexWhere((o) => o.id == p.id);
      if (idx >= 0) projects[idx] = p;
      _scheduleAutoSave();
    }
    notifyListeners();
  }

  void _scheduleAutoSave() {
    if (!enableAutoSave || _project == null) return;
    _autoSaveTimer?.cancel();
    isSaving = true;
    _autoSaveTimer = Timer(const Duration(milliseconds: 600), () {
      saveCurrentProject();
    });
  }

  Future<void> saveCurrentProject({bool forceBackup = false}) async {
    _autoSaveTimer?.cancel();
    final p = _project;
    if (p == null) return;
    isSaving = true;
    notifyListeners();
    try {
      await storage.saveProject(p);
      final now = DateTime.now();
      lastSavedAt = now;
      // Create a rolling timestamped backup at most once per minute (or on explicit request)
      if (forceBackup ||
          _lastBackupAt == null ||
          now.difference(_lastBackupAt!) >= const Duration(seconds: 60)) {
        await storage.createBackupSnapshot(p);
        _lastBackupAt = now;
      }
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<List<ProjectBackupInfo>> listCurrentProjectBackups() async {
    final p = _project;
    if (p == null) return [];
    return storage.listBackups(p);
  }

  Future<bool> restoreBackup(ProjectBackupInfo backup) async {
    final p = _project;
    if (p == null) return false;
    pushUndoSnapshot();
    final restored = await storage.loadBackup(backup, folderPath: p.folderPath);
    if (restored == null) return false;
    _project = restored;
    final idx = projects.indexWhere((o) => o.id == restored.id);
    if (idx >= 0) projects[idx] = restored;
    if (enableImageCache) {
      await FontService.loadProjectFonts(restored);
      await imageCache.rebuildForProject(restored);
    }
    await storage.saveProject(restored);
    lastSavedAt = DateTime.now();
    notifyListeners();
    return true;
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
    _autoSaveTimer?.cancel();
    imageCache.clear();
    super.dispose();
  }
}
