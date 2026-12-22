import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_event.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/state/editor_controller.dart';

/// GB Studio-style vertical Event Scripting Editor supporting nested If/Else and Choice branches.
class EventEditorTab extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;

  const EventEditorTab({
    super.key,
    required this.controller,
    required this.strings,
  });

  @override
  State<EventEditorTab> createState() => _EventEditorTabState();
}

class _EventEditorTabState extends State<EventEditorTab> {
  String _selectedHook = 'onInteract';

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final proj = widget.controller.project;
    final scene = widget.controller.currentScene;
    if (proj == null || scene == null) return const SizedBox.shrink();

    // Resolve target: Actor, Trigger, or Scene itself
    GameActor? selectedActor;
    if (widget.controller.selectedActorId != null) {
      for (final a in scene.actors) {
        if (a.id == widget.controller.selectedActorId) selectedActor = a;
      }
    }
    GameTrigger? selectedTrigger;
    if (widget.controller.selectedTriggerId != null) {
      for (final t in scene.triggers) {
        if (t.id == widget.controller.selectedTriggerId) selectedTrigger = t;
      }
    }

    final hooks = _availableHooks(selectedActor, selectedTrigger);
    if (!hooks.contains(_selectedHook)) {
      _selectedHook = hooks.first;
    }

    final activeList =
        _resolveEventList(scene, selectedActor, selectedTrigger, _selectedHook);

    return Column(
      children: [
        // Target & Hook selector bar
        Container(
          color: const Color(0xFF171B2E),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt, color: Color(0xFFFEE761), size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedActor != null
                          ? 'actor:${selectedActor.id}'
                          : (selectedTrigger != null
                              ? 'trigger:${selectedTrigger.id}'
                              : 'scene'),
                      decoration: InputDecoration(
                        labelText: s.t('select_target'),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      dropdownColor: const Color(0xFF1F253E),
                      items: [
                        DropdownMenuItem(
                          value: 'scene',
                          child: Text(
                            '🗺 ${s.t('scene_itself')}: ${scene.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ...scene.actors.map((a) => DropdownMenuItem(
                              value: 'actor:${a.id}',
                              child: Text(
                                '👤 Actor: ${a.name} (${a.x},${a.y})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            )),
                        ...scene.triggers.map((t) => DropdownMenuItem(
                              value: 'trigger:${t.id}',
                              child: Text(
                                '⚡ Trigger: ${t.name}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            )),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        if (val == 'scene') {
                          widget.controller.selectActor(null);
                          widget.controller.selectTrigger(null);
                        } else if (val.startsWith('actor:')) {
                          widget.controller.selectActor(val.substring(6));
                        } else if (val.startsWith('trigger:')) {
                          widget.controller.selectTrigger(val.substring(8));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: s.t('local_variables'),
                    icon: const Icon(Icons.data_object,
                        color: Color(0xFFD175B8), size: 22),
                    onPressed: () => _showLocalVarsModal(
                      context,
                      selectedActor?.localVariables ??
                          selectedTrigger?.localVariables ??
                          scene.localVariables,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: hooks.map((h) {
                    final selected = h == _selectedHook;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(s.t('hook_$h'),
                            style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) => setState(() => _selectedHook = h),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        // Vertical Event Card list
        Expanded(
          child: activeList.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.playlist_add,
                            size: 48, color: Colors.white24),
                        const SizedBox(height: 8),
                        Text(
                          s.t('no_events'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white54),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () =>
                              _showAddEventSheet(context, proj, scene, activeList),
                          icon: const Icon(Icons.add),
                          label: Text(s.t('add_event')),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 90),
                  children: [
                    ..._buildEventCards(
                      context,
                      proj,
                      scene,
                      activeList,
                      depth: 0,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _showAddEventSheet(context, proj, scene, activeList),
                      icon: const Icon(Icons.add),
                      label: Text(s.t('add_event')),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  List<String> _availableHooks(GameActor? actor, GameTrigger? trigger) {
    if (actor != null) {
      return ['onInteract', 'onTouch', 'onInit', 'onHit', 'onDefeat', 'onUpdate'];
    }
    if (trigger != null) {
      return ['onEnter'];
    }
    return ['onInit', 'onUpdate', 'onButton'];
  }

  List<GameEvent> _resolveEventList(
    GameScene scene,
    GameActor? actor,
    GameTrigger? trigger,
    String hook,
  ) {
    if (actor != null) {
      return switch (hook) {
        'onInit' => actor.onInitEvents,
        'onTouch' => actor.onTouchEvents,
        'onHit' => actor.onHitEvents,
        'onDefeat' => actor.onDefeatEvents,
        'onUpdate' => actor.onUpdateEvents,
        _ => actor.onInteractEvents,
      };
    }
    if (trigger != null) {
      return trigger.onEnterEvents;
    }
    return switch (hook) {
      'onUpdate' => scene.onUpdateEvents,
      'onButton' => scene.onButtonEvents,
      _ => scene.onInitEvents,
    };
  }

  List<Widget> _buildEventCards(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    List<GameEvent> list, {
    required int depth,
  }) {
    final s = widget.strings;
    final widgets = <Widget>[];
    for (int i = 0; i < list.length; i++) {
      final ev = list[i];
      final accent = _eventColor(ev.type);
      widgets.add(
        Container(
          margin: EdgeInsets.only(left: depth * 12.0, bottom: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1C2138),
            borderRadius: BorderRadius.circular(10),
            border: Border(
              left: BorderSide(color: accent, width: 4),
              top: const BorderSide(color: Color(0xFF2E3656)),
              right: const BorderSide(color: Color(0xFF2E3656)),
              bottom: const BorderSide(color: Color(0xFF2E3656)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _showEditEventDialog(context, proj, scene, ev),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                  child: Row(
                    children: [
                      Icon(_eventIcon(ev.type), color: accent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('ev_${ev.type.name}'),
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ev.summary(s),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i > 0)
                        IconButton(
                          icon: const Icon(Icons.arrow_upward, size: 16),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          onPressed: () {
                            widget.controller.pushUndoSnapshot();
                            final item = list.removeAt(i);
                            list.insert(i - 1, item);
                            widget.controller.markDirty();
                          },
                        ),
                      if (i < list.length - 1)
                        IconButton(
                          icon: const Icon(Icons.arrow_downward, size: 16),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          onPressed: () {
                            widget.controller.pushUndoSnapshot();
                            final item = list.removeAt(i);
                            list.insert(i + 1, item);
                            widget.controller.markDirty();
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.redAccent),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                        onPressed: () {
                          widget.controller.pushUndoSnapshot();
                          list.removeAt(i);
                          widget.controller.markDirty();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              // Nested If / Else branches
              if (ev.type == GameEventType.ifCondition) ...[
                _buildBranchSection(
                  context,
                  proj,
                  scene,
                  label: s.t('then_branch'),
                  color: const Color(0xFF63C74D),
                  branchEvents: ev.thenEvents,
                  depth: depth + 1,
                ),
                _buildBranchSection(
                  context,
                  proj,
                  scene,
                  label: s.t('else_branch'),
                  color: const Color(0xFFFEAE34),
                  branchEvents: ev.elseEvents,
                  depth: depth + 1,
                ),
              ],
              // Nested Choice branches
              if (ev.type == GameEventType.showChoices) ...[
                for (int cIdx = 0; cIdx < ev.choices.length; cIdx++)
                  _buildBranchSection(
                    context,
                    proj,
                    scene,
                    label: '${s.t('choice_branch')} ${cIdx + 1}: "${ev.choices[cIdx].label}"',
                    color: const Color(0xFF2CE8F5),
                    branchEvents: ev.choices[cIdx].events,
                    depth: depth + 1,
                  ),
              ],
            ],
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _buildBranchSection(
    BuildContext context,
    GameProject proj,
    GameScene scene, {
    required String label,
    required Color color,
    required List<GameEvent> branchEvents,
    required int depth,
  }) {
    final s = widget.strings;
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF131729),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () =>
                    _showAddEventSheet(context, proj, scene, branchEvents),
                icon: Icon(Icons.add, size: 14, color: color),
                label: Text(s.t('add'), style: TextStyle(fontSize: 11, color: color)),
              ),
            ],
          ),
          if (branchEvents.isNotEmpty) ...[
            const SizedBox(height: 6),
            ..._buildEventCards(context, proj, scene, branchEvents, depth: 0),
          ],
        ],
      ),
    );
  }

  Future<void> _showAddEventSheet(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    List<GameEvent> targetList,
  ) async {
    final s = widget.strings;
    final categories = <(String, Color, List<GameEventType>)>[
      (
        s.t('cat_dialogue'),
        const Color(0xFF2CE8F5),
        [GameEventType.showDialogue, GameEventType.showChoices, GameEventType.screenFade]
      ),
      (
        s.t('cat_logic'),
        const Color(0xFFB55088),
        [GameEventType.setVariable, GameEventType.ifCondition, GameEventType.wait]
      ),
      (
        s.t('cat_actor'),
        const Color(0xFF63C74D),
        [
          GameEventType.moveActor,
          GameEventType.setActorVisible,
          GameEventType.setActorAnimation,
          GameEventType.setActorPosition,
        ]
      ),
      (
        s.t('cat_camera'),
        const Color(0xFFFEAE34),
        [GameEventType.cameraControl, GameEventType.cameraShake]
      ),
      (
        s.t('cat_combat'),
        const Color(0xFFE43B44),
        [GameEventType.shootProjectile, GameEventType.modifyHp, GameEventType.setHud]
      ),
      (
        s.t('cat_scene'),
        const Color(0xFF0099DB),
        [GameEventType.changeScene, GameEventType.playSound, GameEventType.playMusic]
      ),
    ];

    final picked = await showModalBottomSheet<GameEventType>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              s.t('add_event'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            for (final cat in categories) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  cat.$1,
                  style: TextStyle(
                      color: cat.$2, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: cat.$3
                    .map((type) => ActionChip(
                          avatar: Icon(_eventIcon(type), size: 16, color: cat.$2),
                          label: Text(s.t('ev_${type.name}'),
                              style: const TextStyle(fontSize: 12)),
                          backgroundColor: const Color(0xFF232944),
                          onPressed: () => Navigator.of(ctx).pop(type),
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );

    if (picked == null || !context.mounted) return;
    widget.controller.pushUndoSnapshot();
    final newEv = GameEvent.createDefault(picked);
    if (picked == GameEventType.changeScene && proj.scenes.isNotEmpty) {
      newEv.params['sceneId'] = proj.scenes.first.id;
    }
    if ((picked == GameEventType.setVariable || picked == GameEventType.ifCondition) &&
        proj.variables.isNotEmpty) {
      newEv.params['varName'] = proj.variables.first.name;
    }
    targetList.add(newEv);
    widget.controller.markDirty();
    await _showEditEventDialog(context, proj, scene, newEv);
  }

  Future<void> _showEditEventDialog(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    GameEvent ev,
  ) async {
    final s = widget.strings;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) {
            void updateParam(String k, dynamic v) {
              setModalState(() => ev.params[k] = v);
              widget.controller.markDirty();
            }

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(_eventIcon(ev.type), color: _eventColor(ev.type)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.t('ev_${ev.type.name}'),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(s.t('close')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._buildParamFields(ev, proj, scene, updateParam, setModalState),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildParamFields(
    GameEvent ev,
    GameProject proj,
    GameScene scene,
    void Function(String, dynamic) setP,
    StateSetter setModalState,
  ) {
    final varNames = proj.variables.map((v) => v.name).toList();
    if (varNames.isEmpty) varNames.add('coins');
    final actorChoices = <(String, String)>[
      ('self', 'Self (Actor hiện tại)'),
      ('player', 'Player (Nhân vật chính)'),
      ...scene.actors.map((a) => (a.id, a.name)),
    ];

    switch (ev.type) {
      case GameEventType.showDialogue:
        return [
          TextFormField(
            initialValue: (ev.params['speaker'] ?? '').toString(),
            decoration: const InputDecoration(labelText: 'Speaker / Người nói'),
            onChanged: (v) => setP('speaker', v),
          ),
          const SizedBox(height: 10),
          TextFormField(
            initialValue: (ev.params['text'] ?? '').toString(),
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Dialogue Text (dùng {coins} để chèn biến)',
            ),
            onChanged: (v) => setP('text', v),
          ),
        ];

      case GameEventType.showChoices:
        return [
          TextFormField(
            initialValue: (ev.params['prompt'] ?? '').toString(),
            decoration: const InputDecoration(labelText: 'Prompt / Câu hỏi'),
            onChanged: (v) => setP('prompt', v),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < ev.choices.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: ev.choices[i].label,
                      decoration: InputDecoration(labelText: 'Option ${i + 1}'),
                      onChanged: (v) {
                        ev.choices[i].label = v;
                        widget.controller.markDirty();
                      },
                    ),
                  ),
                  if (ev.choices.length > 2)
                    IconButton(
                      icon: const Icon(Icons.remove_circle, color: Colors.redAccent),
                      onPressed: () {
                        setModalState(() => ev.choices.removeAt(i));
                        widget.controller.markDirty();
                      },
                    ),
                ],
              ),
            ),
          if (ev.choices.length < 4)
            OutlinedButton.icon(
              onPressed: () {
                setModalState(() => ev.choices
                    .add(EventChoice(label: 'Option ${ev.choices.length + 1}')));
                widget.controller.markDirty();
              },
              icon: const Icon(Icons.add),
              label: const Text('+ Add Choice Option'),
            ),
        ];

      case GameEventType.screenFade:
        return [
          DropdownButtonFormField<String>(
            initialValue: (ev.params['direction'] ?? 'out').toString(),
            decoration: const InputDecoration(labelText: 'Direction'),
            items: const [
              DropdownMenuItem(value: 'out', child: Text('Fade Out (Tối dần)')),
              DropdownMenuItem(value: 'in', child: Text('Fade In (Sáng dần)')),
            ],
            onChanged: (v) => setP('direction', v ?? 'out'),
          ),
          const SizedBox(height: 8),
          Text('Duration: ${ev.params['durationMs'] ?? 400} ms'),
          Slider(
            value: ((ev.params['durationMs'] as num?)?.toDouble() ?? 400).clamp(100, 2000),
            min: 100,
            max: 2000,
            divisions: 19,
            onChanged: (v) => setP('durationMs', v.round()),
          ),
        ];

      case GameEventType.setVariable:
        final scope = (ev.params['varScope'] ?? 'global').toString();
        final localList = _activeLocalVars(scene).map((v) => v.name).toList();
        final pool = scope == 'local'
            ? (localList.isNotEmpty ? localList : ['L0', 'L1', 'L2'])
            : varNames;
        final curVar = (ev.params['varName'] ?? pool.first).toString();
        if (!pool.contains(curVar)) pool.add(curVar);
        return [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: scope,
            decoration: InputDecoration(labelText: widget.strings.t('var_scope')),
            items: [
              DropdownMenuItem(
                  value: 'global',
                  child: Text(widget.strings.t('scope_global'),
                      overflow: TextOverflow.ellipsis)),
              DropdownMenuItem(
                  value: 'local',
                  child: Text(widget.strings.t('scope_local'),
                      overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              final nextScope = v ?? 'global';
              setP('varScope', nextScope);
              final nextPool = nextScope == 'local'
                  ? (localList.isNotEmpty ? localList : ['L0'])
                  : varNames;
              if (nextPool.isNotEmpty) setP('varName', nextPool.first);
            },
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: curVar,
            decoration: const InputDecoration(labelText: 'Variable / Biến'),
            items: pool
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
            onChanged: (v) => setP('varName', v ?? pool.first),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: (ev.params['op'] ?? 'set').toString(),
            decoration: const InputDecoration(labelText: 'Operation'),
            items: const [
              DropdownMenuItem(value: 'set', child: Text('Set (=)')),
              DropdownMenuItem(value: 'add', child: Text('Add (+=)')),
              DropdownMenuItem(value: 'sub', child: Text('Subtract (-=)')),
            ],
            onChanged: (v) => setP('op', v ?? 'set'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: '${ev.params['value'] ?? 1}',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Value (Số nguyên)'),
            onChanged: (v) => setP('value', int.tryParse(v) ?? 0),
          ),
        ];

      case GameEventType.ifCondition:
        final scope = (ev.params['varScope'] ?? 'global').toString();
        final localList = _activeLocalVars(scene).map((v) => v.name).toList();
        final pool = scope == 'local'
            ? (localList.isNotEmpty ? localList : ['L0', 'L1', 'L2'])
            : varNames;
        final curVar = (ev.params['varName'] ?? pool.first).toString();
        if (!pool.contains(curVar)) pool.add(curVar);
        return [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: scope,
            decoration: InputDecoration(labelText: widget.strings.t('var_scope')),
            items: [
              DropdownMenuItem(
                  value: 'global',
                  child: Text(widget.strings.t('scope_global'),
                      overflow: TextOverflow.ellipsis)),
              DropdownMenuItem(
                  value: 'local',
                  child: Text(widget.strings.t('scope_local'),
                      overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              final nextScope = v ?? 'global';
              setP('varScope', nextScope);
              final nextPool = nextScope == 'local'
                  ? (localList.isNotEmpty ? localList : ['L0'])
                  : varNames;
              if (nextPool.isNotEmpty) setP('varName', nextPool.first);
            },
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: curVar,
            decoration: const InputDecoration(labelText: 'Variable / Biến'),
            items: pool
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
            onChanged: (v) => setP('varName', v ?? pool.first),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: (ev.params['op'] ?? '==').toString(),
            decoration: const InputDecoration(labelText: 'Compare'),
            items: const ['==', '!=', '>', '<', '>=', '<=']
                .map((op) => DropdownMenuItem(value: op, child: Text(op)))
                .toList(),
            onChanged: (v) => setP('op', v ?? '=='),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: '${ev.params['value'] ?? 1}',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Compare Value'),
            onChanged: (v) => setP('value', int.tryParse(v) ?? 0),
          ),
        ];

      case GameEventType.wait:
        return [
          Text('Wait: ${ev.params['durationMs'] ?? 500} ms'),
          Slider(
            value: ((ev.params['durationMs'] as num?)?.toDouble() ?? 500).clamp(100, 5000),
            min: 100,
            max: 5000,
            divisions: 49,
            onChanged: (v) => setP('durationMs', v.round()),
          ),
        ];

      case GameEventType.moveActor:
        final tgt = (ev.params['target'] ?? 'self').toString();
        return [
          DropdownButtonFormField<String>(
            initialValue: actorChoices.any((c) => c.$1 == tgt) ? tgt : 'self',
            decoration: const InputDecoration(labelText: 'Target'),
            items: actorChoices
                .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                .toList(),
            onChanged: (v) => setP('target', v ?? 'self'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: '${ev.params['dx'] ?? 1}',
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(labelText: 'Move dX (tiles)'),
                  onChanged: (v) => setP('dx', int.tryParse(v) ?? 0),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: '${ev.params['dy'] ?? 0}',
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(labelText: 'Move dY (tiles)'),
                  onChanged: (v) => setP('dy', int.tryParse(v) ?? 0),
                ),
              ),
            ],
          ),
        ];

      case GameEventType.setActorVisible:
        final tgt = (ev.params['target'] ?? 'self').toString();
        return [
          DropdownButtonFormField<String>(
            initialValue: actorChoices.any((c) => c.$1 == tgt) ? tgt : 'self',
            decoration: const InputDecoration(labelText: 'Actor'),
            items: actorChoices
                .where((c) => c.$1 != 'player')
                .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                .toList(),
            onChanged: (v) => setP('target', v ?? 'self'),
          ),
          SwitchListTile(
            title: const Text('Visible / Hiển thị'),
            value: ev.params['visible'] == true,
            onChanged: (v) => setP('visible', v),
          ),
        ];

      case GameEventType.setActorAnimation:
        final tgt = (ev.params['target'] ?? 'self').toString();
        return [
          DropdownButtonFormField<String>(
            initialValue: actorChoices.any((c) => c.$1 == tgt) ? tgt : 'self',
            decoration: const InputDecoration(labelText: 'Target'),
            items: actorChoices
                .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                .toList(),
            onChanged: (v) => setP('target', v ?? 'self'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: (ev.params['animation'] ?? 'idle_down').toString(),
            decoration: const InputDecoration(
                labelText: 'Animation key (VD: attack, jump, idle_down, hoặc trống để auto)'),
            onChanged: (v) => setP('animation', v),
          ),
        ];

      case GameEventType.setActorPosition:
        final tgt = (ev.params['target'] ?? 'player').toString();
        return [
          DropdownButtonFormField<String>(
            initialValue: actorChoices.any((c) => c.$1 == tgt) ? tgt : 'player',
            decoration: const InputDecoration(labelText: 'Target'),
            items: actorChoices
                .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                .toList(),
            onChanged: (v) => setP('target', v ?? 'player'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: '${ev.params['x'] ?? 2}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Tile X'),
                  onChanged: (v) => setP('x', int.tryParse(v) ?? 0),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: '${ev.params['y'] ?? 2}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Tile Y'),
                  onChanged: (v) => setP('y', int.tryParse(v) ?? 0),
                ),
              ),
            ],
          ),
        ];

      case GameEventType.cameraControl:
        final mode = (ev.params['mode'] ?? 'followPlayer').toString();
        final zoom = ((ev.params['zoom'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0);
        return [
          DropdownButtonFormField<String>(
            initialValue: mode,
            decoration: const InputDecoration(labelText: 'Camera Mode'),
            items: const [
              DropdownMenuItem(value: 'followPlayer', child: Text('Follow Player')),
              DropdownMenuItem(value: 'fixedPoint', child: Text('Fixed Point (X, Y)')),
              DropdownMenuItem(value: 'followActor', child: Text('Follow Actor')),
            ],
            onChanged: (v) => setP('mode', v ?? 'followPlayer'),
          ),
          const SizedBox(height: 8),
          if (mode == 'fixedPoint')
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: '${ev.params['x'] ?? 8}',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Camera Tile X'),
                    onChanged: (v) => setP('x', double.tryParse(v) ?? 8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    initialValue: '${ev.params['y'] ?? 5}',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Camera Tile Y'),
                    onChanged: (v) => setP('y', double.tryParse(v) ?? 5),
                  ),
                ),
              ],
            ),
          if (mode == 'followActor' && scene.actors.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: scene.actors.any((a) => a.id == ev.params['actorId'])
                  ? ev.params['actorId'].toString()
                  : scene.actors.first.id,
              decoration: const InputDecoration(labelText: 'Target Actor'),
              items: scene.actors
                  .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                  .toList(),
              onChanged: (v) => setP('actorId', v ?? ''),
            ),
          const SizedBox(height: 8),
          Text('Zoom: ${zoom.toStringAsFixed(2)}x (Gần / Xa)'),
          Slider(
            value: zoom,
            min: 0.5,
            max: 3.0,
            divisions: 25,
            onChanged: (v) => setP('zoom', double.parse(v.toStringAsFixed(2))),
          ),
          SwitchListTile(
            title: const Text('Smooth transition / Chuyển mượt'),
            value: ev.params['smooth'] != false,
            onChanged: (v) => setP('smooth', v),
          ),
        ];

      case GameEventType.cameraShake:
        return [
          Text('Intensity: ${ev.params['intensity'] ?? 4} px'),
          Slider(
            value: ((ev.params['intensity'] as num?)?.toDouble() ?? 4).clamp(1, 12),
            min: 1,
            max: 12,
            divisions: 11,
            onChanged: (v) => setP('intensity', v.round()),
          ),
          Text('Duration: ${ev.params['durationMs'] ?? 250} ms'),
          Slider(
            value: ((ev.params['durationMs'] as num?)?.toDouble() ?? 250).clamp(100, 1500),
            min: 100,
            max: 1500,
            divisions: 14,
            onChanged: (v) => setP('durationMs', v.round()),
          ),
        ];

      case GameEventType.shootProjectile:
        final shooter = (ev.params['shooter'] ?? 'player').toString();
        return [
          DropdownButtonFormField<String>(
            initialValue: actorChoices.any((c) => c.$1 == shooter) ? shooter : 'player',
            decoration: const InputDecoration(labelText: 'Shooter / Người bắn'),
            items: actorChoices
                .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                .toList(),
            onChanged: (v) => setP('shooter', v ?? 'player'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: (ev.params['direction'] ?? 'facing').toString(),
            decoration: const InputDecoration(labelText: 'Direction'),
            items: const [
              DropdownMenuItem(value: 'facing', child: Text('Facing Direction')),
              DropdownMenuItem(value: 'toPlayer', child: Text('Aim at Player')),
              DropdownMenuItem(value: 'up', child: Text('Up')),
              DropdownMenuItem(value: 'down', child: Text('Down')),
              DropdownMenuItem(value: 'left', child: Text('Left')),
              DropdownMenuItem(value: 'right', child: Text('Right')),
            ],
            onChanged: (v) => setP('direction', v ?? 'facing'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: '${ev.params['damage'] ?? 1}',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Damage / Sát thương'),
            onChanged: (v) => setP('damage', int.tryParse(v) ?? 1),
          ),
        ];

      case GameEventType.modifyHp:
        final tgt = (ev.params['target'] ?? 'player').toString();
        return [
          DropdownButtonFormField<String>(
            initialValue: actorChoices.any((c) => c.$1 == tgt) ? tgt : 'player',
            decoration: const InputDecoration(labelText: 'Target'),
            items: actorChoices
                .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                .toList(),
            onChanged: (v) => setP('target', v ?? 'player'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: '${ev.params['delta'] ?? -1}',
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            decoration: const InputDecoration(
                labelText: 'HP Change (-1 gây sát thương, +1 hồi máu)'),
            onChanged: (v) => setP('delta', int.tryParse(v) ?? -1),
          ),
        ];

      case GameEventType.setHud:
        return [
          SwitchListTile(
            title: const Text('Show HP Bar'),
            value: ev.params['showHp'] == true,
            onChanged: (v) => setP('showHp', v),
          ),
          SwitchListTile(
            title: const Text('Show Score'),
            value: ev.params['showScore'] == true,
            onChanged: (v) => setP('showScore', v),
          ),
          DropdownButtonFormField<String>(
            initialValue: varNames.contains(ev.params['scoreVar'])
                ? ev.params['scoreVar'].toString()
                : varNames.first,
            decoration: const InputDecoration(labelText: 'Score Variable'),
            items: varNames
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
            onChanged: (v) => setP('scoreVar', v ?? varNames.first),
          ),
        ];

      case GameEventType.changeScene:
        final curScene = proj.scenes.any((sc) => sc.id == ev.params['sceneId'])
            ? ev.params['sceneId'].toString()
            : proj.scenes.first.id;
        return [
          DropdownButtonFormField<String>(
            initialValue: curScene,
            decoration: const InputDecoration(labelText: 'Target Scene'),
            items: proj.scenes
                .map((sc) => DropdownMenuItem(value: sc.id, child: Text(sc.name)))
                .toList(),
            onChanged: (v) => setP('sceneId', v ?? curScene),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: '${ev.params['spawnX'] ?? 2}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Spawn X'),
                  onChanged: (v) => setP('spawnX', int.tryParse(v) ?? 2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: '${ev.params['spawnY'] ?? 2}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Spawn Y'),
                  onChanged: (v) => setP('spawnY', int.tryParse(v) ?? 2),
                ),
              ),
            ],
          ),
        ];

      case GameEventType.playSound:
      case GameEventType.playMusic:
        final audios = proj.audioAssets;
        final curAudio = audios.any((a) => a.id == ev.params['audioId'])
            ? ev.params['audioId'].toString()
            : (audios.isNotEmpty ? audios.first.id : '');
        return [
          if (ev.type == GameEventType.playMusic)
            SwitchListTile(
              title: const Text('Stop Music / Dừng nhạc'),
              value: ev.params['stop'] == true,
              onChanged: (v) => setP('stop', v),
            ),
          if (audios.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: curAudio,
              decoration: const InputDecoration(labelText: 'Audio Asset'),
              items: audios
                  .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                  .toList(),
              onChanged: (v) => setP('audioId', v ?? ''),
            ),
        ];
    }
  }

  Color _eventColor(GameEventType t) => switch (t) {
        GameEventType.showDialogue ||
        GameEventType.showChoices ||
        GameEventType.screenFade =>
          const Color(0xFF2CE8F5),
        GameEventType.setVariable ||
        GameEventType.ifCondition ||
        GameEventType.wait =>
          const Color(0xFFD175B8),
        GameEventType.moveActor ||
        GameEventType.setActorVisible ||
        GameEventType.setActorAnimation ||
        GameEventType.setActorPosition =>
          const Color(0xFF63C74D),
        GameEventType.cameraControl || GameEventType.cameraShake =>
          const Color(0xFFFEAE34),
        GameEventType.shootProjectile ||
        GameEventType.modifyHp ||
        GameEventType.setHud =>
          const Color(0xFFE43B44),
        GameEventType.changeScene ||
        GameEventType.playSound ||
        GameEventType.playMusic =>
          const Color(0xFF38B6FF),
      };

  IconData _eventIcon(GameEventType t) => switch (t) {
        GameEventType.showDialogue => Icons.chat_bubble_outline,
        GameEventType.showChoices => Icons.alt_route,
        GameEventType.screenFade => Icons.gradient,
        GameEventType.setVariable => Icons.calculate_outlined,
        GameEventType.ifCondition => Icons.call_split,
        GameEventType.wait => Icons.hourglass_bottom,
        GameEventType.moveActor => Icons.open_with,
        GameEventType.setActorVisible => Icons.visibility_outlined,
        GameEventType.setActorAnimation => Icons.animation,
        GameEventType.setActorPosition => Icons.my_location,
        GameEventType.cameraControl => Icons.videocam_outlined,
        GameEventType.cameraShake => Icons.vibration,
        GameEventType.shootProjectile => Icons.local_fire_department_outlined,
        GameEventType.modifyHp => Icons.favorite_border,
        GameEventType.setHud => Icons.dashboard_outlined,
        GameEventType.changeScene => Icons.meeting_room_outlined,
        GameEventType.playSound => Icons.volume_up_outlined,
        GameEventType.playMusic => Icons.music_note_outlined,
      };

  List<GameVariable> _activeLocalVars(GameScene scene) {
    if (widget.controller.selectedActorId != null) {
      for (final a in scene.actors) {
        if (a.id == widget.controller.selectedActorId) return a.localVariables;
      }
    }
    if (widget.controller.selectedTriggerId != null) {
      for (final t in scene.triggers) {
        if (t.id == widget.controller.selectedTriggerId) return t.localVariables;
      }
    }
    return scene.localVariables;
  }

  Future<void> _showLocalVarsModal(
    BuildContext context,
    List<GameVariable> localVars,
  ) async {
    final s = widget.strings;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: StatefulBuilder(
          builder: (ctx, setM) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.data_object, color: Color(0xFFD175B8)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t('local_variables'),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setM(() {
                          localVars.add(GameVariable(
                            name: 'L${localVars.length}',
                            initialValue: 0,
                          ));
                        });
                        widget.controller.markDirty();
                      },
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(s.t('add')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (int i = 0; i < localVars.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: localVars[i].name,
                            decoration: const InputDecoration(labelText: 'Name'),
                            onChanged: (v) {
                              if (v.trim().isNotEmpty) {
                                localVars[i].name = v.trim();
                                widget.controller.markDirty();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            initialValue: localVars[i].initialValue.toString(),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Init'),
                            onChanged: (v) {
                              localVars[i].initialValue = int.tryParse(v) ?? 0;
                              widget.controller.markDirty();
                            },
                          ),
                        ),
                        if (localVars.length > 1)
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: Colors.redAccent),
                            onPressed: () {
                              setM(() => localVars.removeAt(i));
                              widget.controller.markDirty();
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
