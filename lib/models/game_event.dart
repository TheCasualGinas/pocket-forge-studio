import 'package:pocket_forge/l10n/app_strings.dart';

enum GameEventType {
  showDialogue,
  showChoices,
  screenFade,
  setVariable,
  ifCondition,
  wait,
  moveActor,
  setActorVisible,
  setActorAnimation,
  setActorPosition,
  cameraControl,
  cameraShake,
  shootProjectile,
  modifyHp,
  setHud,
  changeScene,
  playSound,
  playMusic,
}

class EventChoice {
  String label;
  List<GameEvent> events;

  EventChoice({
    required this.label,
    List<GameEvent>? events,
  }) : events = events ?? [];

  Map<String, dynamic> toJson() => {
        'label': label,
        'events': events.map((e) => e.toJson()).toList(),
      };

  factory EventChoice.fromJson(Map<String, dynamic> json) => EventChoice(
        label: json['label'] as String? ?? 'Option',
        events: (json['events'] as List<dynamic>? ?? [])
            .map((e) => GameEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  EventChoice clone() => EventChoice(
        label: label,
        events: events.map((e) => e.clone()).toList(),
      );
}

/// GB Studio-style vertical Event Card supporting nested If/Else and Choice branches.
class GameEvent {
  String id;
  GameEventType type;
  Map<String, dynamic> params;
  List<GameEvent> thenEvents;
  List<GameEvent> elseEvents;
  List<EventChoice> choices;

  GameEvent({
    required this.id,
    required this.type,
    Map<String, dynamic>? params,
    List<GameEvent>? thenEvents,
    List<GameEvent>? elseEvents,
    List<EventChoice>? choices,
  })  : params = params ?? {},
        thenEvents = thenEvents ?? [],
        elseEvents = elseEvents ?? [],
        choices = choices ?? [];

  static int _idCounter = 1000;
  static String nextId() => 'ev_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';

  factory GameEvent.createDefault(GameEventType type) {
    final id = nextId();
    switch (type) {
      case GameEventType.showDialogue:
        return GameEvent(id: id, type: type, params: {
          'speaker': 'NPC',
          'text': 'Xin chào! / Hello there!',
          'portraitSpriteId': '',
        });
      case GameEventType.showChoices:
        return GameEvent(
          id: id,
          type: type,
          params: {'prompt': 'Chọn một hướng? / Choose:'},
          choices: [
            EventChoice(label: 'Có / Yes'),
            EventChoice(label: 'Không / No'),
          ],
        );
      case GameEventType.screenFade:
        return GameEvent(id: id, type: type, params: {
          'direction': 'out',
          'durationMs': 400,
        });
      case GameEventType.setVariable:
        return GameEvent(id: id, type: type, params: {
          'varScope': 'global', // 'global' or 'local'
          'varName': 'coins',
          'op': 'add', // set, add, sub
          'value': 1,
        });
      case GameEventType.ifCondition:
        return GameEvent(
          id: id,
          type: type,
          params: {
            'varScope': 'global', // 'global' or 'local'
            'varName': 'has_key',
            'op': '==', // ==, !=, >, <, >=, <=
            'value': 1,
          },
          thenEvents: [],
          elseEvents: [],
        );
      case GameEventType.wait:
        return GameEvent(id: id, type: type, params: {'durationMs': 500});
      case GameEventType.moveActor:
        return GameEvent(id: id, type: type, params: {
          'target': 'self', // self, player, or actorId
          'dx': 1,
          'dy': 0,
          'speed': 48,
        });
      case GameEventType.setActorVisible:
        return GameEvent(id: id, type: type, params: {
          'target': 'self',
          'visible': false,
        });
      case GameEventType.setActorAnimation:
        return GameEvent(id: id, type: type, params: {
          'target': 'self',
          'animation': 'idle_down',
        });
      case GameEventType.setActorPosition:
        return GameEvent(id: id, type: type, params: {
          'target': 'player',
          'x': 2,
          'y': 2,
        });
      case GameEventType.cameraControl:
        return GameEvent(id: id, type: type, params: {
          'mode': 'followPlayer', // followPlayer, fixedPoint, followActor
          'x': 8,
          'y': 5,
          'actorId': '',
          'zoom': 1.2,
          'smooth': true,
        });
      case GameEventType.cameraShake:
        return GameEvent(id: id, type: type, params: {
          'intensity': 4,
          'durationMs': 250,
        });
      case GameEventType.shootProjectile:
        return GameEvent(id: id, type: type, params: {
          'shooter': 'player', // player, self, actorId
          'direction': 'facing', // facing, toPlayer, up, down, left, right
          'speed': 130,
          'damage': 1,
          'spriteId': '',
        });
      case GameEventType.modifyHp:
        return GameEvent(id: id, type: type, params: {
          'target': 'player', // player, self, actorId
          'delta': -1,
        });
      case GameEventType.setHud:
        return GameEvent(id: id, type: type, params: {
          'showHp': true,
          'showScore': true,
          'scoreVar': 'coins',
        });
      case GameEventType.changeScene:
        return GameEvent(id: id, type: type, params: {
          'sceneId': '',
          'spawnX': 2,
          'spawnY': 2,
          'facing': 'down',
        });
      case GameEventType.playSound:
        return GameEvent(id: id, type: type, params: {
          'audioId': 'sfx_coin',
        });
      case GameEventType.playMusic:
        return GameEvent(id: id, type: type, params: {
          'audioId': '',
          'stop': false,
        });
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'params': params,
        'thenEvents': thenEvents.map((e) => e.toJson()).toList(),
        'elseEvents': elseEvents.map((e) => e.toJson()).toList(),
        'choices': choices.map((c) => c.toJson()).toList(),
      };

  factory GameEvent.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'showDialogue';
    final parsedType = GameEventType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => GameEventType.showDialogue,
    );
    return GameEvent(
      id: json['id'] as String? ?? nextId(),
      type: parsedType,
      params: Map<String, dynamic>.from(json['params'] as Map? ?? {}),
      thenEvents: (json['thenEvents'] as List<dynamic>? ?? [])
          .map((e) => GameEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      elseEvents: (json['elseEvents'] as List<dynamic>? ?? [])
          .map((e) => GameEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      choices: (json['choices'] as List<dynamic>? ?? [])
          .map((c) => EventChoice.fromJson(c as Map<String, dynamic>))
          .toList(),
    );
  }

  GameEvent clone() => GameEvent(
        id: nextId(),
        type: type,
        params: Map<String, dynamic>.from(params),
        thenEvents: thenEvents.map((e) => e.clone()).toList(),
        elseEvents: elseEvents.map((e) => e.clone()).toList(),
        choices: choices.map((c) => c.clone()).toList(),
      );

  String summary(AppStrings s) {
    switch (type) {
      case GameEventType.showDialogue:
        final sp = (params['speaker'] ?? '').toString();
        final txt = (params['text'] ?? '').toString();
        return sp.isEmpty ? '"$txt"' : '$sp: "$txt"';
      case GameEventType.showChoices:
        final prompt = (params['prompt'] ?? '').toString();
        return '$prompt (${choices.length} ${s.t('choice_branch')})';
      case GameEventType.screenFade:
        return 'Fade ${params['direction'] ?? 'out'} (${params['durationMs'] ?? 400}ms)';
      case GameEventType.setVariable:
        final sc = params['varScope'] == 'local' ? '[L]' : '[G]';
        final v = params['varName'] ?? 'var';
        final op = params['op'] ?? 'set';
        final val = params['value'] ?? 0;
        final sym = op == 'add' ? '+=' : (op == 'sub' ? '-=' : '=');
        return '$sc $v $sym $val';
      case GameEventType.ifCondition:
        final sc = params['varScope'] == 'local' ? '[L]' : '[G]';
        return 'IF $sc ${params['varName']} ${params['op']} ${params['value']}';
      case GameEventType.wait:
        return '${params['durationMs'] ?? 500} ms';
      case GameEventType.moveActor:
        return '${params['target'] ?? 'self'} (${params['dx'] ?? 0}, ${params['dy'] ?? 0})';
      case GameEventType.setActorVisible:
        return '${params['target'] ?? 'self'} → ${params['visible'] == true ? 'Show' : 'Hide'}';
      case GameEventType.setActorAnimation:
        return '${params['target'] ?? 'self'} → ${params['animation'] ?? 'idle_down'}';
      case GameEventType.setActorPosition:
        return '${params['target'] ?? 'player'} → (${params['x'] ?? 0}, ${params['y'] ?? 0})';
      case GameEventType.cameraControl:
        return '${params['mode'] ?? 'followPlayer'} | Zoom ${((params['zoom'] ?? 1.0) as num).toStringAsFixed(1)}x';
      case GameEventType.cameraShake:
        return 'Shake ${params['intensity'] ?? 4}px / ${params['durationMs'] ?? 250}ms';
      case GameEventType.shootProjectile:
        return '${params['shooter'] ?? 'player'} → ${params['direction'] ?? 'facing'} (dmg ${params['damage'] ?? 1})';
      case GameEventType.modifyHp:
        final d = (params['delta'] as num?)?.toInt() ?? -1;
        return '${params['target'] ?? 'player'} HP ${d >= 0 ? '+$d' : '$d'}';
      case GameEventType.setHud:
        return 'HP:${params['showHp'] == true ? 'ON' : 'OFF'} | Score:${params['scoreVar'] ?? 'coins'}';
      case GameEventType.changeScene:
        return '→ ${params['sceneId'] ?? '?'} @ (${params['spawnX'] ?? 0}, ${params['spawnY'] ?? 0})';
      case GameEventType.playSound:
        return 'SFX: ${params['audioId'] ?? ''}';
      case GameEventType.playMusic:
        return params['stop'] == true ? 'Stop BGM' : 'BGM: ${params['audioId'] ?? ''}';
    }
  }
}
