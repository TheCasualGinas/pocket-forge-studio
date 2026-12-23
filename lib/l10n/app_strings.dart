import 'package:flutter/foundation.dart';

enum AppLang { vi, en }

/// Bilingual localization store (Vietnamese & English) with 1-tap switching.
class AppStrings extends ChangeNotifier {
  AppLang _lang;

  AppStrings({AppLang initialLang = AppLang.vi}) : _lang = initialLang;

  AppLang get lang => _lang;
  bool get isVi => _lang == AppLang.vi;

  void toggle() {
    _lang = _lang == AppLang.vi ? AppLang.en : AppLang.vi;
    notifyListeners();
  }

  void setLang(AppLang value) {
    if (_lang == value) return;
    _lang = value;
    notifyListeners();
  }

  String t(String key) {
    final entry = _dict[key];
    if (entry == null) return key;
    return isVi ? entry.$1 : entry.$2;
  }

  static const Map<String, (String, String)> _dict = {
    'app_title': ('PocketForge Studio', 'PocketForge Studio'),
    'projects': ('Dự án', 'Projects'),
    'new_project': ('Dự án mới', 'New Project'),
    'demo_project': ('Game mẫu (4 thể loại)', 'Demo Game (4 Genres)'),
    'import_json': ('Nhập .JSON', 'Import .JSON'),
    'export_html': ('Xuất game .HTML', 'Export .HTML Game'),
    'export_json': ('Xuất dự án .JSON', 'Export .JSON Project'),
    'play': ('CHƠI', 'PLAY'),
    'stop': ('Dừng', 'Stop'),
    'save': ('Lưu', 'Save'),
    'saved': ('Đã lưu dự án', 'Project saved'),
    'delete': ('Xóa', 'Delete'),
    'duplicate': ('Nhân bản', 'Duplicate'),
    'cancel': ('Hủy', 'Cancel'),
    'confirm': ('Xác nhận', 'Confirm'),
    'add': ('Thêm', 'Add'),
    'edit': ('Sửa', 'Edit'),
    'close': ('Đóng', 'Close'),
    'tab_scene': ('Scene', 'Scene'),
    'tab_events': ('Events', 'Events'),
    'tab_assets': ('Assets', 'Assets'),
    'tab_project': ('Dự án', 'Project'),

    // Scene Editor
    'scenes': ('Danh sách Scene', 'Scenes'),
    'add_scene': ('Thêm Scene', 'Add Scene'),
    'scene_settings': ('Cài đặt Scene & Camera', 'Scene & Camera Settings'),
    'scene_name': ('Tên Scene', 'Scene Name'),
    'scene_type': ('Thể loại (Scene Type)', 'Scene Type'),
    'scene_size': ('Kích thước bản đồ (Tile)', 'Map Size (Tiles)'),
    'width_tiles': ('Rộng (tiles)', 'Width (tiles)'),
    'height_tiles': ('Cao (tiles)', 'Height (tiles)'),
    'tool_tile': ('Vẽ Tile', 'Tiles'),
    'tool_collision': ('Va chạm', 'Collision'),
    'tool_actor': ('Actor', 'Actors'),
    'tool_trigger': ('Trigger', 'Triggers'),
    'tool_camera': ('Camera', 'Camera'),
    'tool_erase': ('Xóa', 'Erase'),
    'col_none': ('Đi được', 'Walkable'),
    'col_solid': ('Tường cứng', 'Solid Wall'),
    'col_ladder': ('Cầu thang', 'Ladder'),
    'col_hazard': ('Bẫy/Gai', 'Hazard/Spike'),
    'col_oneway': ('Sàn nhảy lên', 'One-Way Platform'),

    // Scene Types
    'type_topDown': ('Top-Down 2D (RPG)', 'Top-Down 2D (RPG)'),
    'type_platformer': ('Platformer 2D (Nhảy)', 'Platformer 2D (Jump)'),
    'type_adventure': ('Adventure / Action (Đánh/Bắn)', 'Adventure / Action'),
    'type_pointAndClick': ('Point & Click / Visual Novel', 'Point & Click / VN'),
    'type_custom': ('Tùy chỉnh (Custom)', 'Custom Hybrid'),

    // Camera & Mechanics
    'camera_settings': ('Cài đặt Camera', 'Camera Settings'),
    'camera_mode': ('Chế độ Camera', 'Camera Mode'),
    'cam_followPlayer': ('Bám theo nhân vật', 'Follow Player'),
    'cam_fixedPoint': ('Cố định tại tọa độ', 'Fixed Point'),
    'cam_followActor': ('Bám theo Actor', 'Follow Actor'),
    'camera_zoom': ('Độ phóng (Zoom)', 'Camera Zoom'),
    'camera_pos': ('Vị trí Camera cố định (Tile)', 'Fixed Camera Position (Tile)'),
    'clamp_bounds': ('Khóa Camera trong mép bản đồ', 'Clamp Camera to Map Bounds'),
    'mechanics_settings': ('Cơ chế & Vật lý (Mở rộng)', 'Mechanics & Physics'),
    'gravity': ('Trọng lực (Gravity)', 'Gravity'),
    'move_speed': ('Tốc độ chạy', 'Move Speed'),
    'jump_force': ('Lực nhảy', 'Jump Force'),
    'allow_attack': ('Cho phép nút B bắn/tấn công', 'Enable B-Button Attack/Shoot'),
    'allow_tap_interact': ('Cho phép chạm màn hình tương tác', 'Enable Tap-to-Interact'),
    'bg_image': ('Ảnh nền PNG (tùy chọn)', 'Background PNG (optional)'),
    'import_bg': ('Nhập ảnh nền PNG', 'Import Background PNG'),
    'clear_bg': ('Xóa ảnh nền', 'Clear Background'),

    // Actors & Triggers
    'actor_inspector': ('Thuộc tính Actor', 'Actor Inspector'),
    'trigger_inspector': ('Thuộc tính Trigger', 'Trigger Inspector'),
    'name': ('Tên', 'Name'),
    'sprite': ('Sprite', 'Sprite'),
    'facing': ('Hướng nhìn', 'Facing'),
    'solid': ('Va chạm cứng (Chặn đi)', 'Solid (Blocks movement)'),
    'visible': ('Hiển thị ban đầu', 'Visible initially'),
    'is_enemy': ('Là kẻ địch (Có thể bị bắn)', 'Is Enemy (Can be damaged)'),
    'max_hp': ('Máu tối đa (HP)', 'Max HP'),
    'contact_damage': ('Sát thương khi chạm', 'Contact Damage'),
    'behavior': ('Hành vi AI có sẵn', 'Built-in AI Behavior'),
    'beh_none': ('Đứng yên', 'Static (None)'),
    'beh_patrolHorizontal': ('Đi tuần ngang', 'Patrol Horizontal'),
    'beh_patrolVertical': ('Đi tuần dọc', 'Patrol Vertical'),
    'beh_wander': ('Đi lang thang ngẫu nhiên', 'Random Wander'),
    'beh_chasePlayer': ('Đuổi theo người chơi', 'Chase Player'),
    'speed': ('Tốc độ', 'Speed'),
    'range_tiles': ('Phạm vi (tiles)', 'Range (tiles)'),
    'edit_events': ('Mở Event Script', 'Edit Event Script'),
    'select_target': ('Chọn đối tượng để sửa Event', 'Select Target to Script'),
    'scene_itself': ('Bản thân Scene', 'Scene Itself'),

    // Event Hooks
    'hook_onInit': ('On Init (Khi vào màn)', 'On Init'),
    'hook_onInteract': ('On Interact (Bấm A / Chạm)', 'On Interact'),
    'hook_onTouch': ('On Touch (Khi đụng vào)', 'On Touch'),
    'hook_onHit': ('On Hit (Khi trúng đạn)', 'On Hit'),
    'hook_onDefeat': ('On Defeat (Khi hết máu)', 'On Defeat'),
    'hook_onUpdate': ('On Update (Lặp định kỳ)', 'On Update'),
    'hook_onEnter': ('On Enter (Khi bước vào vùng)', 'On Enter'),
    'hook_onButton': ('On Button (Bấm nút B)', 'On Button B'),
    'add_event': ('+ Thêm Event', '+ Add Event'),
    'no_events': ('Chưa có Event nào. Bấm "+ Thêm Event" bên dưới!', 'No events yet. Tap "+ Add Event" below!'),
    'then_branch': ('THÌ (Then)', 'THEN'),
    'else_branch': ('NGƯỢC LẠI (Else)', 'ELSE'),
    'choice_branch': ('Lựa chọn', 'Choice'),

    // Event Categories & Types
    'cat_dialogue': ('Hội thoại & UI', 'Dialogue & UI'),
    'cat_logic': ('Biến & Điều kiện', 'Variables & Logic'),
    'cat_actor': ('Actor & Di chuyển', 'Actors & Movement'),
    'cat_camera': ('Camera & Hiệu ứng', 'Camera & FX'),
    'cat_combat': ('Chiến đấu & HUD', 'Combat & HUD'),
    'cat_scene': ('Màn chơi & Âm thanh', 'Scene & Audio'),

    'ev_showDialogue': ('Hiện hộp thoại', 'Show Dialogue'),
    'ev_showChoices': ('Menu lựa chọn (Choice)', 'Show Choice Menu'),
    'ev_screenFade': ('Chuyển cảnh mờ (Fade)', 'Screen Fade'),
    'ev_setVariable': ('Đặt / Cộng / Trừ Biến', 'Set / Modify Variable'),
    'ev_ifCondition': ('Điều kiện Nếu (If / Else)', 'If / Else Condition'),
    'ev_wait': ('Chờ (Wait)', 'Wait'),
    'ev_moveActor': ('Di chuyển Actor', 'Move Actor'),
    'ev_setActorVisible': ('Ẩn / Hiện Actor', 'Show / Hide Actor'),
    'ev_setActorAnimation': ('Đổi Animation Actor', 'Set Actor Animation'),
    'ev_setActorPosition': ('Dịch chuyển tức thì', 'Teleport Actor'),
    'ev_cameraControl': ('Chỉnh Camera & Zoom', 'Camera Pan & Zoom'),
    'ev_cameraShake': ('Rung màn hình (Shake)', 'Camera Shake'),
    'ev_shootProjectile': ('Bắn đạn (Projectile)', 'Shoot Projectile'),
    'ev_modifyHp': ('Cộng / Trừ Máu (HP)', 'Modify HP / Damage'),
    'ev_setHud': ('Bật / Tắt HUD', 'Configure HUD'),
    'ev_changeScene': ('Chuyển sang Scene khác', 'Change Scene'),
    'ev_playSound': ('Phát hiệu ứng âm (SFX)', 'Play Sound (SFX)'),
    'ev_playMusic': ('Phát / Dừng nhạc nền', 'Play / Stop Music'),

    // Assets & Animation Mapper
    'sprites': ('Sprites & Animation', 'Sprites & Animations'),
    'tilesets': ('Tilesets', 'Tilesets'),
    'audio': ('Âm thanh & Nhạc', 'Audio & Music'),
    'import_png_sprite': ('Nhập PNG SpriteSheet', 'Import PNG SpriteSheet'),
    'new_pixel_sprite': ('Tạo Sprite Pixel mới', 'New Pixel Sprite'),
    'import_png_tileset': ('Nhập PNG Tileset', 'Import PNG Tileset'),
    'import_audio': ('Nhập file âm thanh (WAV/MP3/OGG)', 'Import Audio (WAV/MP3/OGG)'),
    'frame_size': ('Kích thước 1 frame (px)', 'Frame Size (px)'),
    'anim_mapper': ('Gán Frame cho Thao tác (Animation)', 'Action Animation Mapper'),
    'pixel_editor': ('Vẽ Pixel nhanh', 'Quick Pixel Editor'),
    'add_frame': ('+ Thêm Frame', '+ Add Frame'),
    'dup_frame': ('Nhân bản Frame', 'Duplicate Frame'),
    'flip_x': ('Lật ngang (Flip X)', 'Flip Horizontal'),
    'loop': ('Lặp lại (Loop)', 'Loop'),
    'fps': ('Tốc độ (FPS)', 'FPS'),
    'select_frames_hint': ('Chạm các frame bên trên để thêm vào chuỗi animation của thao tác này:', 'Tap frames above to build the animation sequence for this action:'),
    'action_state': ('Thao tác / Trạng thái', 'Action / State'),
    'add_custom_action': ('+ Thao tác tùy chỉnh', '+ Custom Action'),

    // Project Settings
    'project_settings': ('Cài đặt Dự án', 'Project Settings'),
    'resolution': ('Độ phân giải game', 'Game Resolution'),
    'tile_size': ('Kích thước Tile', 'Tile Size'),
    'start_scene': ('Scene bắt đầu', 'Start Scene'),
    'player_sprite': ('Sprite nhân vật chính', 'Player Sprite'),
    'player_start': ('Vị trí bắt đầu nhân vật', 'Player Start Position'),
    'hud_settings': ('Hiển thị HUD (Máu & Điểm)', 'HUD Settings (HP & Score)'),
    'show_hp': ('Hiện thanh máu HP', 'Show HP Bar'),
    'show_score': ('Hiện điểm / xu trên HUD', 'Show Score / Coins'),
    'score_var': ('Biến hiển thị điểm', 'Score Variable'),
    'variables': ('Biến & Cờ (Variables / Flags)', 'Variables & Flags'),
    'add_variable': ('+ Thêm Biến', '+ Add Variable'),
    'export_share': ('Xuất & Chia sẻ', 'Export & Share'),
    'export_success': ('Đã xuất file thành công:', 'Exported successfully:'),

    // Playtest
    'playtest': ('Chơi thử', 'Playtest'),
    'restart': ('Chơi lại', 'Restart'),
    'game_over': ('HẾT MÁU! Bấm Chơi lại', 'GAME OVER! Tap Restart'),
    'tap_to_continue': ('Bấm A hoặc chạm để tiếp tục ▼', 'Press A or tap to continue ▼'),
    'hint_point_click': ('Chạm trực tiếp vào vật thể trên màn hình!', 'Tap directly on objects on screen!'),

    // v0.2 Project Hub, Folder Storage & Auto-Update
    'empty_project': ('Dự án trống (Empty)', 'Empty Project'),
    'empty_project_sub': ('1 Scene trống, tự xây từ đầu', '1 blank scene, build from scratch'),
    'new_project_sub': ('Chọn độ phân giải, thể loại hoặc Game mẫu', 'Choose resolution, genre, or Demo'),
    'open_in_folder': ('Mở trong thư mục', 'Open in Folder'),
    'recent_projects': ('Dự án hiện có', 'Existing Projects'),
    'sync_folder': ('Đồng bộ assets/', 'Sync assets/'),
    'synced_assets': ('Đã đồng bộ thư mục assets/', 'Synced assets/ folder'),
    'grant_storage': ('Cấp quyền thư mục /PocketForge', 'Grant /PocketForge Storage'),
    'storage_ready': ('Lưu tại /storage/emulated/0/PocketForge', 'Stored in /storage/emulated/0/PocketForge'),
    'check_update': ('Kiểm tra cập nhật', 'Check Update'),
    'update_available': ('Có bản cập nhật mới!', 'Update Available!'),
    'up_to_date': ('Bạn đang dùng bản mới nhất', 'You are up to date'),
    'update_now': ('Cập nhật ngay', 'Update Now'),
    'downloading_apk': ('Đang tải bản cập nhật APK...', 'Downloading APK update...'),
    'update_safe_note': ('Dự án trong /PocketForge sẽ được sao lưu & nâng cấp an toàn, không mất dữ liệu.', 'Projects in /PocketForge are safely backed up & migrated without data loss.'),
    'back_to_hub': ('Về menu Dự án', 'Project Hub'),

    // v0.2 World Canvas & Scene Modes
    'tab_world': ('World', 'World'),
    'world_hint': ('Kéo thả sắp xếp Scene • Chạm vào Scene để vẽ Map / Object / Events', 'Drag scenes to arrange • Tap a Scene to edit Map / Objects / Events'),
    'mode_map': ('Vẽ Map & Layer', 'Map & Layers'),
    'mode_objects': ('Object & Camera', 'Objects & Camera'),
    'mode_events': ('Event Scripting', 'Event Scripting'),
    'back_to_world': ('Về World Canvas', 'Back to World'),
    'open_scene': ('Mở chỉnh sửa Scene', 'Open Scene Editor'),

    // v0.2 Layer System
    'layers': ('Các lớp (Layers)', 'Layers'),
    'add_layer': ('+ Thêm Layer', '+ Add Layer'),
    'layer_parallaxBg': ('Nền Parallax (BG)', 'Parallax Background'),
    'layer_tile': ('Lớp Tile', 'Tile Layer'),
    'layer_entities': ('Lớp Entity (Actor/Player)', 'Entities Layer'),
    'layer_foreground': ('Lớp Foreground (Che trên)', 'Foreground Layer'),
    'layer_ui': ('Lớp UI / HUD', 'UI / HUD Layer'),
    'parallax_x': ('Tốc độ Parallax X', 'Parallax Speed X'),
    'parallax_y': ('Tốc độ Parallax Y', 'Parallax Speed Y'),
    'repeat_x': ('Lặp ngang vô tận', 'Repeat Horizontally'),
    'ui_widgets': ('Các phần tử UI / HUD', 'UI / HUD Widgets'),
    'add_ui_widget': ('+ Thêm Widget HUD', '+ Add HUD Widget'),

    // v0.2 Global & Local Variables
    'var_scope': ('Phạm vi Biến', 'Variable Scope'),
    'scope_global': ('Global (Toàn game)', 'Global (All Scenes)'),
    'scope_local': ('Local (Riêng Scene/Actor, reset khi rời Scene)', 'Local (Per Scene/Actor, resets on leave)'),
    'local_variables': ('Biến Local (Reset khi rời Scene)', 'Local Variables (Reset on Scene Leave)'),

    // v0.2 Fonts
    'fonts': ('Fonts', 'Fonts'),
    'import_font': ('Nhập Font (.TTF / .OTF)', 'Import Font (.TTF / .OTF)'),
    'default_font': ('Font mặc định của Game', 'Default Game Font'),
    'font_preview_sample': ('Xin chào! ★♥◆ Hello 日本語 한국어 123 ±×÷', 'Xin chào! ★♥◆ Hello 日本語 한국어 123 ±×÷'),

    // v0.3 Minimalist UI, Presets, Long-Press Drag, Auto-Save & Backups
    'new_scene_title': ('Tạo Scene mới', 'Create New Scene'),
    'scene_name_required': ('Vui lòng nhập tên Scene', 'Please enter a scene name'),
    'unit_tiles': ('Tiles', 'Tiles'),
    'unit_pixels': ('Pixels', 'Pixels'),
    'tile_px_size': ('Kích cỡ 1 Tile (px)', 'Tile Size (px)'),
    'width_px': ('Rộng (px)', 'Width (px)'),
    'height_px': ('Cao (px)', 'Height (px)'),
    'presets': ('Preset kích cỡ', 'Size Presets'),
    'save_preset': ('Lưu Preset', 'Save Preset'),
    'preset_name': ('Tên Preset mới', 'New Preset Name'),
    'preset_saved': ('Đã lưu Preset mới', 'Preset saved'),
    'long_press_move': ('Giữ lâu vào Scene để kéo • Chạm để mở thanh thao tác', 'Long-press Scene to move • Tap for actions'),
    'fit_view': ('Vừa màn hình', 'Fit View'),
    'auto_saved': ('Đã tự động lưu', 'Auto-saved'),
    'saving': ('Đang lưu...', 'Saving...'),
    'backups': ('Bản sao lưu (Backups)', 'Backups'),
    'create_backup': ('Tạo Backup ngay', 'Create Backup Now'),
    'restore_backup': ('Khôi phục', 'Restore'),
    'backup_restored': ('Đã khôi phục bản sao lưu', 'Backup restored'),
    'no_backups': ('Chưa có bản sao lưu nào.', 'No backups yet.'),
    'undo': ('Hoàn tác (Undo)', 'Undo'),
    'redo': ('Làm lại (Redo)', 'Redo'),

    // v0.3.1 Enhanced Auto-Update
    'update_check_failed': ('Không kiểm tra được cập nhật', 'Update check failed'),
    'update_download_failed': ('Tải APK thất bại', 'APK download failed'),
    'install_perm_needed': (
      'Cần bật quyền "Cài đặt ứng dụng không xác định" cho PocketForge Studio rồi bấm Cài đặt ngay.',
      'Enable "Install unknown apps" permission for PocketForge Studio, then tap Install Now.'
    ),
    'grant_install_perm': ('Bật quyền cài APK', 'Allow APK Install'),
    'install_downloaded': ('Cài đặt ngay (đã tải)', 'Install Downloaded APK'),
    'open_in_browser': ('Mở link tải trên trình duyệt', 'Download in Browser'),
    'app_update': ('Cập nhật ứng dụng', 'App Update'),

    // v0.3.3 Delete Scene & View/Scene Size
    'delete_scene': ('Xóa Scene', 'Delete Scene'),
    'delete_scene_confirm': ('Bạn có chắc muốn xóa Scene', 'Delete scene'),
    'scene_deleted': ('Đã xóa Scene (bấm Undo để hoàn tác)', 'Scene deleted (tap Undo to restore)'),
    'no_scenes_hint': ('Chưa có Scene nào • Bấm + để tạo Scene mới', 'No scenes yet • Tap + to create a Scene'),
    'need_scene_to_play': ('Hãy tạo ít nhất 1 Scene trước khi chạy thử', 'Create at least 1 Scene before playing'),
    'view_size': ('Kích cỡ View (Màn hình game)', 'View Size (Game Viewport)'),
    'view_size_hint': ('Độ phân giải khung hình camera khi chơi thử và xuất game.', 'Camera viewport resolution for playtest and exported HTML game.'),
    'swap_orientation': ('Đổi ngang / dọc', 'Swap Landscape / Portrait'),
    'resize_scene': ('Đổi kích cỡ Scene', 'Resize Scene'),
    'size_short': ('Cỡ', 'Size'),
    'sync_scene_to_view': ('Đổi luôn kích cỡ Scene đang chọn khớp View', 'Also resize active Scene to match View'),
    'project_resolution': ('Độ phân giải Project', 'Project Resolution'),
    'project_resolution_hint': (
      'Áp dụng chung cho tất cả Scene, khung camera và game xuất ra.',
      'Applies uniformly to all Scenes, camera viewport, and exported game.'
    ),
    'shrink_confirm_title': ('Cảnh báo thu hẹp kích cỡ', 'Confirm Smaller Size'),
    'shrink_confirm_body': (
      'Kích cỡ mới nhỏ hơn kích cỡ gốc. Khi thu hẹp, phần bản đồ ngoài mép sẽ bị cắt và các sprite / vật thể ở vùng ngoài có thể bị dịch chuyển hoặc mất vị trí. Bạn có chắc muốn tiếp tục?',
      'The new size is smaller than the original. Shrinking will crop outer map tiles and may move or lose sprites/objects outside the new bounds. Continue?'
    ),
    'confirm_shrink': ('Vẫn thu hẹp', 'Confirm Shrink'),
    'inherited_project_size': ('Dùng chung độ phân giải Project', 'Uses Project Resolution'),

    // v0.4.0 Godot + GB Studio Scene Editor, Shapes, Scene Tree & Special Player Actor
    'mode_navigate': ('Điều hướng', 'Select'),
    'mode_paint': ('Vẽ Map', 'Paint'),
    'tool_select': ('Chọn / Kéo', 'Select / Move'),
    'tool_brush': ('Cọ vẽ', 'Brush'),
    'tool_pan': ('Di chuyển', 'Pan'),
    'scene_tree': ('Cây Layer & Object', 'Scene Tree & Layers'),
    'player_actor': ('Player (Nhân vật chính)', 'Player (Main Actor)'),
    'player_settings': ('Cấu hình Player', 'Player Inspector'),
    'default_anim': ('Animation mặc định', 'Default Animation'),
    'collider_title': ('Collision (Va chạm)', 'CollisionShape2D'),
    'collider_enabled': ('Bật va chạm (Chặn đi)', 'Enable Collision'),
    'shape_rect': ('Chữ nhật', 'Rect'),
    'shape_circle': ('Tròn', 'Circle'),
    'shape_slopeLeft': ('Dốc /', 'Slope /'),
    'shape_slopeRight': ('Dốc \\', 'Slope \\'),
    'shape_triangleUp': ('Tam giác △', 'Triangle △'),
    'col_size_small': ('Nhỏ', 'Small'),
    'col_size_medium': ('Vừa', 'Medium'),
    'col_size_full': ('1 Tile', '1 Tile'),
    'col_size_large': ('Lớn', 'Large'),
    'cam_static_xy': ('Static (Tọa độ X, Y)', 'Static (X, Y)'),
    'entities_group': ('Đối tượng (Entities)', 'Entities'),
    'clear_collisions': ('Xóa hết Collision', 'Clear All Collisions'),
    'tap_place_collision': ('Chạm map để đặt Collision • Chạm vào hình có sẵn để chỉnh/xóa', 'Tap map to place Collision • Tap existing shape to edit/delete'),
    'tap_select_actor': ('Chạm chọn & kéo thả Player / Actor / Trigger / Collision', 'Tap to select & drag Player / Actor / Trigger / Collision'),
    'open_player_config': ('Chỉnh Player', 'Edit Player'),
  };
}
