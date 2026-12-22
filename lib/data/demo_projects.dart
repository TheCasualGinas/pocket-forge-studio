import 'package:pocket_forge/models/game_event.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

/// Builds starter projects & hand-crafted 16x16 retro pixel art sprites/tiles.
class DemoProjects {
  static const Map<String, int> _charMap = {
    '.': -1, // transparent
    '0': 0,  // ink black
    '1': 1,  // dark navy
    '2': 2,  // steel blue
    '3': 3,  // muted slate
    '4': 4,  // silver
    '5': 5,  // pale mist
    '6': 6,  // white
    '7': 7,  // crimson
    '8': 8,  // ruby red
    '9': 9,  // orange
    'a': 10, // gold amber
    'b': 11, // yellow
    'c': 12, // leaf green
    'd': 13, // forest green
    'e': 14, // deep pine
    'f': 15, // dark teal
    'g': 16, // ocean blue
    'h': 17, // sky blue
    'i': 18, // cyan
    'j': 19, // purple
    'k': 20, // magenta
    'l': 21, // pink
    'm': 22, // skin light
    'n': 23, // warm tan
    'o': 24, // brown
    'p': 25, // dark wood
    'q': 26, // espresso
    'r': 27, // brick
    's': 28, // rust
    't': 29, // ochre
    'u': 30, // cream
    'v': 31, // blood red
  };

  static List<int> _art(List<String> rows) {
    final pixels = List<int>.filled(16 * 16, -1);
    for (int y = 0; y < 16 && y < rows.length; y++) {
      final row = rows[y];
      for (int x = 0; x < 16 && x < row.length; x++) {
        pixels[y * 16 + x] = _charMap[row[x]] ?? -1;
      }
    }
    return pixels;
  }

  static List<AudioAsset> defaultAudioAssets() => [
        AudioAsset(id: 'sfx_coin', name: 'Coin / Xu', kind: 'sfx', builtinPreset: 'coin'),
        AudioAsset(id: 'sfx_jump', name: 'Jump / Nhảy', kind: 'sfx', builtinPreset: 'jump'),
        AudioAsset(id: 'sfx_talk', name: 'Talk / Thoại', kind: 'sfx', builtinPreset: 'talk'),
        AudioAsset(id: 'sfx_shoot', name: 'Shoot / Bắn', kind: 'sfx', builtinPreset: 'shoot'),
        AudioAsset(id: 'sfx_hit', name: 'Hit / Đánh', kind: 'sfx', builtinPreset: 'hit'),
        AudioAsset(id: 'sfx_door', name: 'Door / Mở cửa', kind: 'sfx', builtinPreset: 'door'),
        AudioAsset(id: 'sfx_win', name: 'Win / Chiến thắng', kind: 'sfx', builtinPreset: 'win'),
        AudioAsset(id: 'sfx_select', name: 'Select / Chọn', kind: 'sfx', builtinPreset: 'select'),
      ];

  static TilesetAsset defaultTileset() {
    // 0: Grass, 1: Path, 2: Stone Wall, 3: Water, 4: Tree, 5: Dungeon Floor,
    // 6: Brick Platform, 7: Ladder, 8: Spikes, 9: Wood Floor, 10: Portal Tile
    final tiles = <List<int>>[
      // 0: Grass
      _art([
        'cccccccccccccccc',
        'ccdcccccddcccccc',
        'cccccccccccccccc',
        'cccccddccccccccc',
        'ccccccccccccdccc',
        'cdcccccccccccccc',
        'ccccccccdccccccc',
        'cccccccccccccccc',
        'cccccccccccdcccc',
        'cccdcccccccccccc',
        'cccccccccccccccc',
        'cccccccdcccccccc',
        'cccccccccccccdcc',
        'cdccccccdccccccc',
        'cccccccccccccccc',
        'ccccdccccccccccc',
      ]),
      // 1: Dirt Path
      _art([
        'nnnnnnnnnnnnnnnn',
        'nntnnnnnnnnmnnnn',
        'nnnnnnnnnnnnnnnn',
        'nnnnnmnnnnnntnnn',
        'nnnnnnnnnnnnnnnn',
        'ntnnnnnnntnnnnnn',
        'nnnnnnnnnnnnmnnn',
        'nnnnnnnnnnnnnnnn',
        'nnmnnnnnnnnnnnnn',
        'nnnnnnnntnnnnnnn',
        'nnnnnnnnnnnnnnnn',
        'nnnnnmnnnnnnnntn',
        'ntnnnnnnnnnnnnnn',
        'nnnnnnnnmnnnnnnn',
        'nnnnnnnnnnnnnnnn',
        'nnntnnnnnnnmnnnn',
      ]),
      // 2: Stone Wall
      _art([
        '1111111111111111',
        '1333333133333331',
        '1344443134444431',
        '1333333133333331',
        '1111111111111111',
        '1333133333313331',
        '1343134444313431',
        '1333133333313331',
        '1111111111111111',
        '1333333133333331',
        '1344443134444431',
        '1333333133333331',
        '1111111111111111',
        '1222122222212221',
        '1222122222212221',
        '1111111111111111',
      ]),
      // 3: Water
      _art([
        'gggggggggggggggg',
        'gghhggggggghhggg',
        'ggghhhgggggghhgg',
        'gggggggggggggggg',
        'gggggggggggggggg',
        'gggggghhgggggggg',
        'ggggggghhhgggggg',
        'gggggggggggggggg',
        'ghhggggggggghhgg',
        'gghhhgggggggghgg',
        'gggggggggggggggg',
        'gggggggggggggggg',
        'gggggghhhggggggg',
        'ggggggghhggggggg',
        'gggggggggggggggg',
        'gggggggggggggggg',
      ]),
      // 4: Tree on grass
      _art([
        'ccccceeeeeeccccc',
        'ccceeedddddeeccc',
        'cceeedddddcdeecc',
        'ceedddccdddddeec',
        'cedddccccdddddec',
        'ceddccccccddddec',
        'ceddddccddddddec',
        'ceedddddddddddec',
        'cceedddddddddecc',
        'ccceeedddddeeccc',
        'ccccceeppeeccccc',
        'ccccccopppcccccc',
        'ccccccopppcccccc',
        'cccccpoppppccccc',
        'ccccccdppdcccccc',
        'cccccccccccccccc',
      ]),
      // 5: Dungeon Floor
      _art([
        '1111111111111111',
        '1222222222222221',
        '1222222222222221',
        '1222222122222221',
        '1222222222222221',
        '1222222222222221',
        '1222222222222221',
        '1222222222222221',
        '1111111111111111',
        '1222222222222221',
        '1222222222222221',
        '1222222222222221',
        '1222222222222221',
        '1222222222222221',
        '1222222222222221',
        '1111111111111111',
      ]),
      // 6: Brick Platform
      _art([
        'aaaaaaaaaaaaaaaa',
        '9999999999999999',
        'rrrrrrrrrrrrrrrr',
        'rrpprrrrrrpprrrr',
        'rrrrrrrrrrrrrrrr',
        'pppppppppppppppp',
        '................',
        '................',
        '................',
        '................',
        '................',
        '................',
        '................',
        '................',
        '................',
        '................',
      ]),
      // 7: Ladder
      _art([
        '..oo........oo..',
        '..oo........oo..',
        '..oaaaaaaaaaao..',
        '..oo........oo..',
        '..oo........oo..',
        '..oo........oo..',
        '..oaaaaaaaaaao..',
        '..oo........oo..',
        '..oo........oo..',
        '..oo........oo..',
        '..oaaaaaaaaaao..',
        '..oo........oo..',
        '..oo........oo..',
        '..oo........oo..',
        '..oaaaaaaaaaao..',
        '..oo........oo..',
      ]),
      // 8: Spikes
      _art([
        '................',
        '................',
        '................',
        '................',
        '................',
        '................',
        '...6.......6....',
        '...6.......6....',
        '..565.....565...',
        '..545.....545...',
        '.45444...45444..',
        '.43434...43434..',
        '3433333.3433333.',
        '2322222223222222',
        '1111111111111111',
        '1111111111111111',
      ]),
      // 9: Wooden Floor
      _art([
        'pppppppppppppppp',
        'oooooooooooooooo',
        'ootooooooooooooo',
        'pppppppppppppppp',
        'ooooooooooooooto',
        'oooooooooooooooo',
        'pppppppppppppppp',
        'ooooootooooooooo',
        'oooooooooooooooo',
        'pppppppppppppppp',
        'ooooooooooootooo',
        'oooooooooooooooo',
        'pppppppppppppppp',
        'ooootooooooooooo',
        'oooooooooooooooo',
        'pppppppppppppppp',
      ]),
      // 10: Magic Portal Tile
      _art([
        '111111jjjj111111',
        '1111jjkkkkjj1111',
        '111jkkiiiikkj111',
        '11jkii6666iikj11',
        '1jki66iiii66ikj1',
        '1jki6i1111i6ikj1',
        'jki6i1jjjj1i6ikj',
        'jki6i1jkkj1i6ikj',
        'jki6i1jkkj1i6ikj',
        'jki6i1jjjj1i6ikj',
        '1jki6i1111i6ikj1',
        '1jki66iiii66ikj1',
        '11jkii6666iikj11',
        '111jkkiiiikkj111',
        '1111jjkkkkjj1111',
        '111111jjjj111111',
      ]),
    ];

    return TilesetAsset(
      id: 'ts_main',
      name: 'Retro World 16x16',
      tileSize: 16,
      pixelTiles: tiles,
      tileNames: [
        'Grass',
        'Path',
        'Stone Wall',
        'Water',
        'Tree',
        'Dungeon Floor',
        'Platform',
        'Ladder',
        'Spikes',
        'Wood Floor',
        'Portal',
      ],
    );
  }

  static List<SpriteAsset> defaultSprites() {
    // 1. Hero sprite (5 frames: 0=idle, 1=walk1, 2=walk2, 3=jump, 4=attack)
    final heroIdle = _art([
      '.....000000.....',
      '....08888880....',
      '...0888888880...',
      '...00mmmmmm00...',
      '...0m0mmmm0m0...',
      '...0mmmmmmmm0...',
      '....00mmmm00....',
      '...0hhgggggg0...',
      '..0hggggggggg0..',
      '..0m0gggggg0m0..',
      '..000gaaaag000..',
      '....0gggggg0....',
      '....02200220....',
      '....02200220....',
      '...00pp00pp00...',
      '...0000..0000...',
    ]);
    final heroWalk1 = _art([
      '.....000000.....',
      '....08888880....',
      '...0888888880...',
      '...00mmmmmm00...',
      '...0m0mmmm0m0...',
      '...0mmmmmmmm0...',
      '....00mmmm00....',
      '...0hhgggggg0...',
      '..0hggggggggg0..',
      '..0m0gggggg0m0..',
      '...00gaaaag00...',
      '....0gggggg0....',
      '...0220..0220...',
      '..0pp0....0220..',
      '..000......0pp0.',
      '............000.',
    ]);
    final heroWalk2 = _art([
      '.....000000.....',
      '....08888880....',
      '...0888888880...',
      '...00mmmmmm00...',
      '...0m0mmmm0m0...',
      '...0mmmmmmmm0...',
      '....00mmmm00....',
      '...0hhgggggg0...',
      '..0hggggggggg0..',
      '..0m0gggggg0m0..',
      '...00gaaaag00...',
      '....0gggggg0....',
      '...0220..0220...',
      '...0220...0pp0..',
      '..0pp0.....000..',
      '..000...........',
    ]);
    final heroJump = _art([
      '.....000000.....',
      '....08888880....',
      '...0888888880...',
      '..0m0mmmmmm0m0..',
      '..000m0mm0m000..',
      '...00mmmmmm00...',
      '....0hhgggg0....',
      '...0hggggggg0...',
      '...00gaaaag00...',
      '....0gggggg0....',
      '...0220000220...',
      '..0pp0....0pp0..',
      '..000......000..',
      '................',
      '................',
      '................',
    ]);
    final heroAttack = _art([
      '.....000000.....',
      '....08888880....',
      '...0888888880...',
      '...00mmmmmm00...',
      '...0m0mmmm0m0...',
      '...0mmmmmmmm0.66',
      '....00mmmm00.6ii',
      '...0hhgggggg06i.',
      '..0hggggggggm6..',
      '..0m0gggggga0...',
      '...00gaaaag0....',
      '....0gggggg0....',
      '....02200220....',
      '....02200220....',
      '...00pp00pp00...',
      '...0000..0000...',
    ]);

    final hero = SpriteAsset(
      id: 'spr_hero',
      name: 'Hero',
      frameWidth: 16,
      frameHeight: 16,
      pixelFrames: [heroIdle, heroWalk1, heroWalk2, heroJump, heroAttack],
      animations: {
        'idle_down': SpriteAnimation(frames: [0], fps: 4),
        'idle_up': SpriteAnimation(frames: [0], fps: 4),
        'idle_right': SpriteAnimation(frames: [0], fps: 4),
        'idle_left': SpriteAnimation(frames: [0], fps: 4, flipX: true),
        'walk_down': SpriteAnimation(frames: [1, 0, 2, 0], fps: 8),
        'walk_up': SpriteAnimation(frames: [1, 0, 2, 0], fps: 8),
        'walk_right': SpriteAnimation(frames: [1, 2], fps: 8),
        'walk_left': SpriteAnimation(frames: [1, 2], fps: 8, flipX: true),
        'jump': SpriteAnimation(frames: [3], fps: 4, loop: false),
        'fall': SpriteAnimation(frames: [3], fps: 4, loop: false),
        'attack': SpriteAnimation(frames: [4, 0], fps: 10, loop: false),
      },
    );

    // 2. Elder / Wizard NPC (2 frames)
    final elder0 = _art([
      '......0000......',
      '.....0jjjj0.....',
      '....0jjbbjj0....',
      '...0jjjjjjjj0...',
      '..000000000000..',
      '....0m0mm0m0....',
      '....0mmmmmm0....',
      '...0666666660...',
      '...0665665660...',
      '...0j666666j0...',
      '..0jjj6666jjj0..',
      '..0jjjjjjjjjj0..',
      '...0jjjjjjjj0...',
      '...0jjjjjjjj0...',
      '...0000000000...',
      '................',
    ]);
    final elder1 = _art([
      '................',
      '......0000......',
      '.....0jjjj0.....',
      '....0jjbbjj0....',
      '...0jjjjjjjj0...',
      '..000000000000..',
      '....0m0mm0m0....',
      '....0mmmmmm0....',
      '...0666666660...',
      '...0665665660...',
      '...0j666666j0...',
      '..0jjj6666jjj0..',
      '..0jjjjjjjjjj0..',
      '...0jjjjjjjj0...',
      '...0000000000...',
      '................',
    ]);
    final elder = SpriteAsset(
      id: 'spr_elder',
      name: 'Elder NPC',
      pixelFrames: [elder0, elder1],
      animations: {
        'idle_down': SpriteAnimation(frames: [0, 1], fps: 2.5),
      },
    );

    // 3. Slime Enemy (2 frames)
    final slime0 = _art([
      '................',
      '................',
      '................',
      '.....000000.....',
      '...00cccccc00...',
      '..0cc66cccccc0..',
      '.0ccc66ccccccc0.',
      '.0ccccccccccccc0',
      '.0cc00cccc00cc0.',
      '.0cc00cccc00cc0.',
      '.0cccccccccccc0.',
      '.0ccdddddddddd0.',
      '.0dddddddddddd0.',
      '..000000000000..',
      '................',
      '................',
    ]);
    final slime1 = _art([
      '................',
      '................',
      '................',
      '................',
      '................',
      '....00000000....',
      '..00cccccccc00..',
      '.0cc66cccccccc0.',
      '0ccccccccccccc00',
      '0ccc00cccc00ccc0',
      '0ccc00cccc00ccc0',
      '0ccdddddddddddd0',
      '.0dddddddddddd0.',
      '..000000000000..',
      '................',
      '................',
    ]);
    final slime = SpriteAsset(
      id: 'spr_slime',
      name: 'Slime Enemy',
      pixelFrames: [slime0, slime1],
      animations: {
        'idle_down': SpriteAnimation(frames: [0, 1], fps: 4),
        'walk_left': SpriteAnimation(frames: [0, 1], fps: 6),
        'walk_right': SpriteAnimation(frames: [0, 1], fps: 6, flipX: true),
      },
    );

    // 4. Coin (2 spinning frames)
    final coin0 = _art([
      '................',
      '................',
      '.....000000.....',
      '....0abbbba0....',
      '...0ab6bbbaa0...',
      '...0ab6abbaa0...',
      '...0abbabbaa0...',
      '...0abbabbaa0...',
      '...0abbabbaa0...',
      '...0aababaa90...',
      '....0aaaaa90....',
      '.....000000.....',
      '................',
      '................',
      '................',
      '................',
    ]);
    final coin1 = _art([
      '................',
      '................',
      '......0000......',
      '.....0abba0.....',
      '.....0a6ba0.....',
      '.....0a6ba0.....',
      '.....0abba0.....',
      '.....0abba0.....',
      '.....0abba0.....',
      '.....0aaa90.....',
      '.....0aaa90.....',
      '......0000......',
      '................',
      '................',
      '................',
      '................',
    ]);
    final coin = SpriteAsset(
      id: 'spr_coin',
      name: 'Gold Coin',
      pixelFrames: [coin0, coin1],
      animations: {
        'idle_down': SpriteAnimation(frames: [0, 1], fps: 5),
      },
    );

    // 5. Door
    final door = SpriteAsset(
      id: 'spr_door',
      name: 'Locked Door',
      pixelFrames: [
        _art([
          '..000000000000..',
          '.00pppppppppp00.',
          '.0poooooooooop0.',
          '.0poooooooooop0.',
          '.0poppppppppop0.',
          '.0poooooooooop0.',
          '.0poooooooooop0.',
          '.0poooooooaaop0.',
          '.0poooooooaaop0.',
          '.0poppppppppop0.',
          '.0poooooooooop0.',
          '.0poooooooooop0.',
          '.0poooooooooop0.',
          '.0poooooooooop0.',
          '.00pppppppppp00.',
          '..000000000000..',
        ]),
      ],
      animations: {
        'idle_down': SpriteAnimation(frames: [0], fps: 1),
      },
    );

    // 6. Treasure Chest
    final chest = SpriteAsset(
      id: 'spr_chest',
      name: 'Treasure Chest',
      pixelFrames: [
        _art([
          '................',
          '................',
          '..000000000000..',
          '.0aaaaaaaaaaaa0.',
          '.0aooooooooooa0.',
          '.0aooooooooooa0.',
          '.00000aaaa00000.',
          '.0apppa66apppa0.',
          '.0aoooa00aoooa0.',
          '.0aooooooooooa0.',
          '.0aooooooooooa0.',
          '.0aaaaaaaaaaaa0.',
          '..000000000000..',
          '................',
          '................',
          '................',
        ]),
      ],
      animations: {
        'idle_down': SpriteAnimation(frames: [0], fps: 1),
      },
    );

    // 7. Fireball Projectile
    final fireball = SpriteAsset(
      id: 'spr_fireball',
      name: 'Fireball',
      pixelFrames: [
        _art([
          '................',
          '................',
          '................',
          '......0000......',
          '....00888800....',
          '...0889999880...',
          '...089bbbb980...',
          '...089b66b980...',
          '...089b66b980...',
          '...089bbbb980...',
          '...0889999880...',
          '....00888800....',
          '......0000......',
          '................',
          '................',
          '................',
        ]),
      ],
      animations: {
        'idle_down': SpriteAnimation(frames: [0], fps: 8),
      },
    );

    return [hero, elder, slime, coin, door, chest, fireball];
  }

  /// Creates a complete 4-scene demo project showcasing Top-Down RPG, Platformer,
  /// Adventure/Action (Shooting & AI Chase), and Point & Click / Visual Novel!
  static GameProject createStarterDemo() {
    // --- SCENE 1: Top-Down RPG Village (20x14) ---
    final scene1 = GameScene(
      id: 'scene_village',
      name: '1. Làng Khởi Đầu (Top-Down)',
      widthTiles: 20,
      heightTiles: 14,
      tilesetId: 'ts_main',
      backgroundColorIndex: 14,
      sceneType: SceneType.topDown,
      mechanics: SceneMechanics.forSceneType(
        SceneType.topDown,
        projectileSpriteId: 'spr_fireball',
      ),
      camera: SceneCameraConfig(
        mode: CameraMode.followPlayer,
        zoom: 1.0,
        clampToBounds: true,
      ),
    );
    // Border trees & dirt road
    for (int y = 0; y < scene1.heightTiles; y++) {
      for (int x = 0; x < scene1.widthTiles; x++) {
        if (x == 0 || y == 0 || x == scene1.widthTiles - 1 || y == scene1.heightTiles - 1) {
          scene1.setTile(x, y, 4); // Tree
          scene1.setCollision(x, y, CollisionType.solid);
        } else if (y == 6 || y == 7 || (x >= 9 && x <= 10 && y >= 2 && y <= 11)) {
          scene1.setTile(x, y, 1); // Dirt path
        } else if (x >= 14 && x <= 17 && y >= 9 && y <= 11) {
          scene1.setTile(x, y, 3); // Pond water
          scene1.setCollision(x, y, CollisionType.solid);
        } else {
          scene1.setTile(x, y, 0); // Grass
        }
      }
    }
    // Stone house wall around door
    for (int x = 14; x <= 18; x++) {
      scene1.setTile(x, 2, 2);
      scene1.setCollision(x, 2, CollisionType.solid);
      scene1.setTile(x, 3, 2);
      scene1.setCollision(x, 3, CollisionType.solid);
    }
    scene1.setTile(16, 3, 1);
    scene1.setCollision(16, 3, CollisionType.none);

    scene1.actors.addAll([
      GameActor(
        id: 'act_elder',
        name: 'Trưởng Làng',
        spriteId: 'spr_elder',
        x: 7,
        y: 5,
        solid: true,
        onInteractEvents: [
          GameEvent(id: 'ev_e1', type: GameEventType.playSound, params: {'audioId': 'sfx_talk'}),
          GameEvent(
            id: 'ev_e2',
            type: GameEventType.ifCondition,
            params: {'varName': 'has_key', 'op': '==', 'value': 1},
            thenEvents: [
              GameEvent(id: 'ev_e3', type: GameEventType.showDialogue, params: {
                'speaker': 'Trưởng Làng',
                'text': 'Cháu đã có Chìa Khóa rồi! Hãy mở cánh cửa phía Đông Bắc nhé.',
              }),
            ],
            elseEvents: [
              GameEvent(id: 'ev_e4', type: GameEventType.showDialogue, params: {
                'speaker': 'Trưởng Làng',
                'text': 'Chào mừng đến PocketForge! Mọi thứ ở đây đều làm bằng Event không cần code.',
              }),
              GameEvent(
                id: 'ev_e5',
                type: GameEventType.showChoices,
                params: {'prompt': 'Cháu có muốn nhận Chìa Khóa vào Hang Nền Tảng không?'},
                choices: [
                  EventChoice(
                    label: 'Có, cho cháu xin!',
                    events: [
                      GameEvent(id: 'ev_e6', type: GameEventType.setVariable, params: {
                        'varName': 'has_key',
                        'op': 'set',
                        'value': 1,
                      }),
                      GameEvent(id: 'ev_e7', type: GameEventType.playSound, params: {'audioId': 'sfx_win'}),
                      GameEvent(id: 'ev_e8', type: GameEventType.showDialogue, params: {
                        'speaker': 'Hệ thống',
                        'text': 'Nhận được [Chìa Khóa]! Hãy đi tới cánh cửa bên phải.',
                      }),
                    ],
                  ),
                  EventChoice(
                    label: 'Để sau ạ',
                    events: [
                      GameEvent(id: 'ev_e9', type: GameEventType.showDialogue, params: {
                        'speaker': 'Trưởng Làng',
                        'text': 'Cứ dạo quanh nhặt xu trước nhé!',
                      }),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GameActor(
        id: 'act_coin_1',
        name: 'Xu Vàng 1',
        spriteId: 'spr_coin',
        x: 10,
        y: 9,
        solid: false,
        onTouchEvents: [
          GameEvent(id: 'ev_c1', type: GameEventType.playSound, params: {'audioId': 'sfx_coin'}),
          GameEvent(id: 'ev_c2', type: GameEventType.setVariable, params: {
            'varName': 'coins',
            'op': 'add',
            'value': 1,
          }),
          GameEvent(id: 'ev_c3', type: GameEventType.setActorVisible, params: {
            'target': 'self',
            'visible': false,
          }),
        ],
      ),
      GameActor(
        id: 'act_coin_2',
        name: 'Xu Vàng 2',
        spriteId: 'spr_coin',
        x: 12,
        y: 6,
        solid: false,
        onTouchEvents: [
          GameEvent(id: 'ev_c4', type: GameEventType.playSound, params: {'audioId': 'sfx_coin'}),
          GameEvent(id: 'ev_c5', type: GameEventType.setVariable, params: {
            'varName': 'coins',
            'op': 'add',
            'value': 1,
          }),
          GameEvent(id: 'ev_c6', type: GameEventType.setActorVisible, params: {
            'target': 'self',
            'visible': false,
          }),
        ],
      ),
      GameActor(
        id: 'act_door',
        name: 'Cửa Hang Động',
        spriteId: 'spr_door',
        x: 16,
        y: 3,
        solid: true,
        onInteractEvents: [
          GameEvent(
            id: 'ev_d1',
            type: GameEventType.ifCondition,
            params: {'varName': 'has_key', 'op': '==', 'value': 1},
            thenEvents: [
              GameEvent(id: 'ev_d2', type: GameEventType.playSound, params: {'audioId': 'sfx_door'}),
              GameEvent(id: 'ev_d3', type: GameEventType.showDialogue, params: {
                'speaker': 'Cửa Hang',
                'text': 'Cạch! Cửa đã mở. Tiến vào màn Platformer 2D!',
              }),
              GameEvent(id: 'ev_d4', type: GameEventType.changeScene, params: {
                'sceneId': 'scene_platformer',
                'spawnX': 2,
                'spawnY': 8,
                'facing': 'right',
              }),
            ],
            elseEvents: [
              GameEvent(id: 'ev_d5', type: GameEventType.cameraShake, params: {
                'intensity': 3,
                'durationMs': 200,
              }),
              GameEvent(id: 'ev_d6', type: GameEventType.showDialogue, params: {
                'speaker': 'Cửa Hang',
                'text': 'Cửa đang khóa! Hãy nói chuyện với Trưởng Làng trước.',
              }),
            ],
          ),
        ],
      ),
    ]);

    // --- SCENE 2: Platformer Cave (24x11) ---
    final scene2 = GameScene(
      id: 'scene_platformer',
      name: '2. Hang Nền Tảng (Platformer)',
      widthTiles: 24,
      heightTiles: 11,
      tilesetId: 'ts_main',
      backgroundColorIndex: 1,
      sceneType: SceneType.platformer,
      mechanics: SceneMechanics.forSceneType(
        SceneType.platformer,
        projectileSpriteId: 'spr_fireball',
      ),
      camera: SceneCameraConfig(
        mode: CameraMode.followPlayer,
        zoom: 1.0,
        clampToBounds: true,
      ),
    );
    for (int y = 0; y < scene2.heightTiles; y++) {
      for (int x = 0; x < scene2.widthTiles; x++) {
        scene2.setTile(x, y, -1); // Empty sky/cave bg
        if (y == scene2.heightTiles - 1 || x == 0 || x == scene2.widthTiles - 1) {
          scene2.setTile(x, y, 2);
          scene2.setCollision(x, y, CollisionType.solid);
        }
      }
    }
    // Platforms & Ladder & Spikes
    for (int x = 5; x <= 9; x++) {
      scene2.setTile(x, 7, 6);
      scene2.setCollision(x, 7, CollisionType.oneWay);
    }
    for (int x = 11; x <= 16; x++) {
      scene2.setTile(x, 5, 6);
      scene2.setCollision(x, 5, CollisionType.oneWay);
    }
    for (int y = 5; y <= 9; y++) {
      scene2.setTile(16, y, 7); // Ladder
      scene2.setCollision(16, y, CollisionType.ladder);
    }
    scene2.setTile(10, 9, 8);
    scene2.setCollision(10, 9, CollisionType.hazard);
    scene2.setTile(21, 9, 10); // Portal to Arena

    scene2.actors.addAll([
      GameActor(
        id: 'act_p_slime',
        name: 'Slime Tuần Tra',
        spriteId: 'spr_slime',
        x: 13,
        y: 4,
        solid: false,
        isEnemy: true,
        contactDamage: 1,
        behavior: ActorBehavior.patrolHorizontal,
        behaviorSpeed: 30,
        behaviorRange: 2,
      ),
      GameActor(
        id: 'act_p_coin',
        name: 'Xu Platform',
        spriteId: 'spr_coin',
        x: 7,
        y: 6,
        solid: false,
        onTouchEvents: [
          GameEvent(id: 'ev_pc1', type: GameEventType.playSound, params: {'audioId': 'sfx_coin'}),
          GameEvent(id: 'ev_pc2', type: GameEventType.setVariable, params: {
            'varName': 'coins',
            'op': 'add',
            'value': 1,
          }),
          GameEvent(id: 'ev_pc3', type: GameEventType.setActorVisible, params: {
            'target': 'self',
            'visible': false,
          }),
        ],
      ),
    ]);

    scene2.triggers.add(
      GameTrigger(
        id: 'trig_to_arena',
        name: 'Cổng tới Đấu Trường',
        x: 21,
        y: 9,
        width: 1,
        height: 1,
        onEnterEvents: [
          GameEvent(id: 'ev_ta1', type: GameEventType.playSound, params: {'audioId': 'sfx_door'}),
          GameEvent(id: 'ev_ta2', type: GameEventType.changeScene, params: {
            'sceneId': 'scene_arena',
            'spawnX': 2,
            'spawnY': 5,
            'facing': 'right',
          }),
        ],
      ),
    );

    // --- SCENE 3: Adventure / Action Arena (18x11) ---
    final scene3 = GameScene(
      id: 'scene_arena',
      name: '3. Đấu Trường (Action)',
      widthTiles: 18,
      heightTiles: 11,
      tilesetId: 'ts_main',
      backgroundColorIndex: 0,
      sceneType: SceneType.adventure,
      mechanics: SceneMechanics.forSceneType(
        SceneType.adventure,
        projectileSpriteId: 'spr_fireball',
      ),
      camera: SceneCameraConfig(
        mode: CameraMode.followPlayer,
        zoom: 1.0,
        clampToBounds: true,
      ),
      onInitEvents: [
        GameEvent(id: 'ev_ar_init', type: GameEventType.showDialogue, params: {
          'speaker': 'Hướng dẫn',
          'text': 'Chế độ Action! Bấm nút B để bắn cầu lửa hạ Slime Boss!',
        }),
      ],
    );
    for (int y = 0; y < scene3.heightTiles; y++) {
      for (int x = 0; x < scene3.widthTiles; x++) {
        if (x == 0 || y == 0 || x == scene3.widthTiles - 1 || y == scene3.heightTiles - 1) {
          scene3.setTile(x, y, 2);
          scene3.setCollision(x, y, CollisionType.solid);
        } else {
          scene3.setTile(x, y, 5);
        }
      }
    }
    scene3.setTile(15, 5, 10);

    scene3.actors.addAll([
      GameActor(
        id: 'act_boss',
        name: 'Slime Boss',
        spriteId: 'spr_slime',
        x: 12,
        y: 5,
        solid: false,
        isEnemy: true,
        maxHp: 3,
        contactDamage: 1,
        behavior: ActorBehavior.chasePlayer,
        behaviorSpeed: 32,
        behaviorRange: 8,
        onHitEvents: [
          GameEvent(id: 'ev_bh1', type: GameEventType.playSound, params: {'audioId': 'sfx_hit'}),
          GameEvent(id: 'ev_bh2', type: GameEventType.cameraShake, params: {
            'intensity': 4,
            'durationMs': 180,
          }),
        ],
        onDefeatEvents: [
          GameEvent(id: 'ev_bd1', type: GameEventType.playSound, params: {'audioId': 'sfx_win'}),
          GameEvent(id: 'ev_bd2', type: GameEventType.setVariable, params: {
            'varName': 'coins',
            'op': 'add',
            'value': 5,
          }),
          GameEvent(id: 'ev_bd3', type: GameEventType.showDialogue, params: {
            'speaker': 'Chiến thắng!',
            'text': 'Bạn đã đánh bại Slime Boss! Hãy bước vào cổng tím bên phải để tới Phòng Bí Ẩn.',
          }),
        ],
      ),
    ]);
    scene3.triggers.add(
      GameTrigger(
        id: 'trig_to_mystery',
        name: 'Cổng Phòng Bí Ẩn',
        x: 15,
        y: 5,
        width: 1,
        height: 1,
        onEnterEvents: [
          GameEvent(id: 'ev_tm1', type: GameEventType.changeScene, params: {
            'sceneId': 'scene_mystery',
            'spawnX': 8,
            'spawnY': 7,
            'facing': 'up',
          }),
        ],
      ),
    );

    // --- SCENE 4: Point & Click / Visual Novel Mystery Room (16x9) ---
    final scene4 = GameScene(
      id: 'scene_mystery',
      name: '4. Phòng Bí Ẩn (Point & Click)',
      widthTiles: 16,
      heightTiles: 9,
      tilesetId: 'ts_main',
      backgroundColorIndex: 26,
      sceneType: SceneType.pointAndClick,
      mechanics: SceneMechanics.forSceneType(
        SceneType.pointAndClick,
        projectileSpriteId: 'spr_fireball',
      ),
      camera: SceneCameraConfig(
        mode: CameraMode.fixedPoint,
        fixedX: 8,
        fixedY: 4.5,
        zoom: 1.0,
        clampToBounds: true,
      ),
      onInitEvents: [
        GameEvent(id: 'ev_m_init', type: GameEventType.showDialogue, params: {
          'speaker': 'Phòng Bí Ẩn',
          'text': 'Chế độ Point & Click! Chạm trực tiếp vào Pháp Sư hoặc Rương Kho Báu trên màn hình!',
        }),
      ],
    );
    for (int y = 0; y < scene4.heightTiles; y++) {
      for (int x = 0; x < scene4.widthTiles; x++) {
        if (x == 0 || y == 0 || x == scene4.widthTiles - 1 || y == scene4.heightTiles - 1) {
          scene4.setTile(x, y, 2);
          scene4.setCollision(x, y, CollisionType.solid);
        } else {
          scene4.setTile(x, y, 9);
        }
      }
    }
    scene4.actors.addAll([
      GameActor(
        id: 'act_chest',
        name: 'Rương Kho Báu',
        spriteId: 'spr_chest',
        x: 11,
        y: 4,
        solid: true,
        onInteractEvents: [
          GameEvent(id: 'ev_ch_zoom', type: GameEventType.cameraControl, params: {
            'mode': 'fixedPoint',
            'x': 11,
            'y': 4,
            'zoom': 1.6,
            'smooth': true,
          }),
          GameEvent(id: 'ev_ch_sfx', type: GameEventType.playSound, params: {'audioId': 'sfx_win'}),
          GameEvent(id: 'ev_ch_dlg', type: GameEventType.showDialogue, params: {
            'speaker': 'Rương Kho Báu',
            'text': 'Camera tự zoom lại gần! Bạn đã hoàn thành hành trình Demo 4 thể loại!',
          }),
          GameEvent(id: 'ev_ch_reset', type: GameEventType.cameraControl, params: {
            'mode': 'fixedPoint',
            'x': 8,
            'y': 4.5,
            'zoom': 1.0,
            'smooth': true,
          }),
        ],
      ),
      GameActor(
        id: 'act_wizard_hint',
        name: 'Pháp Sư Gợi Ý',
        spriteId: 'spr_elder',
        x: 5,
        y: 4,
        solid: true,
        onInteractEvents: [
          GameEvent(id: 'ev_wh1', type: GameEventType.playSound, params: {'audioId': 'sfx_talk'}),
          GameEvent(
            id: 'ev_wh2',
            type: GameEventType.showChoices,
            params: {'prompt': 'Bạn muốn quay về Làng Khởi Đầu không?'},
            choices: [
              EventChoice(
                label: 'Quay về Làng',
                events: [
                  GameEvent(id: 'ev_wh3', type: GameEventType.changeScene, params: {
                    'sceneId': 'scene_village',
                    'spawnX': 3,
                    'spawnY': 6,
                    'facing': 'right',
                  }),
                ],
              ),
              EventChoice(
                label: 'Ở lại khám phá',
                events: [
                  GameEvent(id: 'ev_wh4', type: GameEventType.showDialogue, params: {
                    'speaker': 'Pháp Sư',
                    'text': 'Hãy thử chạm vào Rương Kho Báu để xem hiệu ứng Camera Zoom!',
                  }),
                ],
              ),
            ],
          ),
        ],
      ),
    ]);

    // Set World Canvas layout positions for clean left-to-right GB Studio graph arrows
    scene1.worldX = 60;
    scene1.worldY = 90;
    scene2.worldX = 360;
    scene2.worldY = 70;
    scene3.worldX = 680;
    scene3.worldY = 90;
    scene4.worldX = 980;
    scene4.worldY = 90;

    return GameProject(
      id: 'demo_pixel_quest',
      name: 'Pixel Quest (Demo 4 Thể Loại)',
      resolutionWidth: 256,
      resolutionHeight: 144,
      tileSize: 16,
      startSceneId: scene1.id,
      playerSpriteId: 'spr_hero',
      playerStartX: 3,
      playerStartY: 6,
      playerMaxHp: 5,
      hud: HudConfig(showHp: true, showScore: true, scoreVariable: 'coins'),
      variables: [
        GameVariable(name: 'coins', initialValue: 0, isFlag: false),
        GameVariable(name: 'has_key', initialValue: 0, isFlag: true),
      ],
      sprites: defaultSprites(),
      tilesets: [defaultTileset()],
      audioAssets: defaultAudioAssets(),
      scenes: [scene1, scene2, scene3, scene4],
    );
  }

  /// Creates a clean blank project ready to edit with starter hero & tileset.
  static GameProject createBlankProject({
    required String name,
    int resolutionWidth = 256,
    int resolutionHeight = 144,
    SceneType initialType = SceneType.topDown,
  }) {
    final scene = GameScene(
      id: 'scene_1',
      name: 'Scene 1',
      worldX: 80,
      worldY: 80,
      widthTiles: 20,
      heightTiles: 12,
      tilesetId: 'ts_main',
      backgroundColorIndex: 14,
      sceneType: initialType,
      mechanics: SceneMechanics.forSceneType(
        initialType,
        projectileSpriteId: 'spr_fireball',
      ),
      camera: SceneCameraConfig(mode: CameraMode.followPlayer, zoom: 1.0),
    );
    for (int y = 0; y < scene.heightTiles; y++) {
      for (int x = 0; x < scene.widthTiles; x++) {
        if (x == 0 || y == 0 || x == scene.widthTiles - 1 || y == scene.heightTiles - 1) {
          scene.setTile(x, y, 2);
          scene.setCollision(x, y, CollisionType.solid);
        } else {
          scene.setTile(x, y, initialType == SceneType.platformer ? -1 : 0);
        }
      }
    }
    return GameProject(
      id: 'proj_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      resolutionWidth: resolutionWidth,
      resolutionHeight: resolutionHeight,
      tileSize: 16,
      startSceneId: scene.id,
      playerSpriteId: 'spr_hero',
      playerStartX: 3,
      playerStartY: initialType == SceneType.platformer ? 9 : 5,
      playerMaxHp: 5,
      hud: HudConfig(showHp: true, showScore: true, scoreVariable: 'coins'),
      variables: [
        GameVariable(name: 'coins', initialValue: 0, isFlag: false),
        GameVariable(name: 'flag_1', initialValue: 0, isFlag: true),
      ],
      sprites: defaultSprites(),
      tilesets: [defaultTileset()],
      audioAssets: defaultAudioAssets(),
      scenes: [scene],
    );
  }

  /// Creates an ultra-minimal Empty Project (1 completely blank scene on empty World Canvas).
  static GameProject createEmptyProject({String name = 'Empty Project'}) {
    final scene = GameScene(
      id: 'scene_1',
      name: 'Scene 1',
      worldX: 100,
      worldY: 100,
      widthTiles: 16,
      heightTiles: 9,
      tilesetId: 'ts_main',
      backgroundColorIndex: 0,
      sceneType: SceneType.topDown,
      tiles: List<int>.filled(16 * 9, -1),
      collisions: List<int>.filled(16 * 9, 0),
    );
    return GameProject(
      id: 'empty_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      resolutionWidth: 256,
      resolutionHeight: 144,
      tileSize: 16,
      startSceneId: scene.id,
      playerSpriteId: 'spr_hero',
      playerStartX: 2,
      playerStartY: 2,
      playerMaxHp: 5,
      hud: HudConfig(showHp: true, showScore: false, scoreVariable: 'score'),
      variables: [
        GameVariable(name: 'score', initialValue: 0, isFlag: false),
      ],
      sprites: [defaultSprites().first],
      tilesets: [defaultTileset()],
      audioAssets: defaultAudioAssets(),
      scenes: [scene],
    );
  }
}
