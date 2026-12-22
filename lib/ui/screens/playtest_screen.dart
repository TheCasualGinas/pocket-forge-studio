import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:pocket_forge/engine/game_canvas_painter.dart';
import 'package:pocket_forge/engine/game_runtime.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/engine/retro_audio_service.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/services/font_service.dart';

/// Responsive Portrait & Landscape Playtest Screen with 60fps Canvas,
/// Typewriter Dialogue, Choice Menu, Touch Tap-to-Interact, and Virtual Gamepad.
class PlaytestScreen extends StatefulWidget {
  final GameProject project;
  final PixelImageCache cache;
  final AppStrings strings;
  final String? initialSceneId;

  const PlaytestScreen({
    super.key,
    required this.project,
    required this.cache,
    required this.strings,
    this.initialSceneId,
  });

  @override
  State<PlaytestScreen> createState() => _PlaytestScreenState();
}

class _PlaytestScreenState extends State<PlaytestScreen>
    with SingleTickerProviderStateMixin {
  late final RetroAudioService _audio;
  late final GameRuntime _runtime;
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _audio = RetroAudioService();
    _runtime = GameRuntime(
      project: widget.project,
      audio: _audio,
      initialSceneId: widget.initialSceneId,
    );
    _ticker = createTicker((elapsed) {
      final dt = _lastElapsed == Duration.zero
          ? 0.016
          : (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
      _lastElapsed = elapsed;
      _runtime.update(dt);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _audio.stopAll();
    _audio.dispose();
    _runtime.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Scaffold(
      backgroundColor: const Color(0xFF0E101A),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape = constraints.maxWidth > constraints.maxHeight;
            return AnimatedBuilder(
              animation: _runtime,
              builder: (context, _) {
                if (isLandscape) {
                  return _buildLandscapeLayout(s);
                }
                return _buildPortraitLayout(s);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar(AppStrings s, {bool compact = false}) {
    return Container(
      height: compact ? 40 : 46,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFF171B2E),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: s.t('stop'),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _runtime.currentScene.id,
                dropdownColor: const Color(0xFF1D2238),
                isExpanded: true,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                items: widget.project.scenes
                    .map((sc) => DropdownMenuItem(
                          value: sc.id,
                          child: Text(sc.name, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (id) {
                  if (id != null) {
                    _runtime.loadScene(
                      id,
                      spawnX: widget.project.playerStartX,
                      spawnY: widget.project.playerStartY,
                    );
                  }
                },
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              _muted ? Icons.volume_off : Icons.volume_up,
              color: Colors.white70,
              size: 20,
            ),
            onPressed: () {
              setState(() {
                _muted = !_muted;
                _audio.enabled = !_muted;
                if (_muted) _audio.stopAll();
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.replay, color: Color(0xFFFEE761), size: 20),
            tooltip: s.t('restart'),
            onPressed: () => _runtime.reset(initialSceneId: widget.initialSceneId),
          ),
        ],
      ),
    );
  }

  Widget _buildViewport(AppStrings s) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTapDown: (details) {
                final worldPos = GameCanvasPainter.screenToWorld(
                  details.localPosition,
                  size,
                  _runtime,
                );
                if (worldPos != null) {
                  _runtime.tapWorld(worldPos.dx, worldPos.dy);
                }
              },
              child: CustomPaint(
                painter: GameCanvasPainter(
                  runtime: _runtime,
                  cache: widget.cache,
                ),
                size: size,
              ),
            ),
            if (_runtime.currentScene.sceneType == SceneType.pointAndClick &&
                _runtime.activeDialogue == null &&
                _runtime.activeChoices == null)
              Positioned(
                bottom: 8,
                left: 12,
                right: 12,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        s.t('hint_point_click'),
                        style: const TextStyle(
                            color: Color(0xFF2CE8F5), fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ),
            if (_runtime.activeDialogue != null) _buildDialogueOverlay(s),
            if (_runtime.activeChoices != null) _buildChoicesOverlay(),
            if (_runtime.gameOver) _buildGameOverOverlay(s),
          ],
        );
      },
    );
  }

  Widget _buildDialogueOverlay(AppStrings s) {
    final dlg = _runtime.activeDialogue!;
    final fontFam = widget.project.resolveDefaultFont().familyName;
    return Positioned(
      left: 10,
      right: 10,
      bottom: 8,
      child: GestureDetector(
        onTap: () => _runtime.pressA(),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xF0101426),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFC0CBDC), width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dlg.speaker.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    dlg.speaker,
                    style: TextStyle(
                      color: const Color(0xFFFEE761),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      fontFamily: fontFam,
                      fontFamilyFallback: FontService.universalFallbacks,
                    ),
                  ),
                ),
              Text(
                dlg.visibleText,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.35,
                  fontFamily: fontFam,
                  fontFamilyFallback: FontService.universalFallbacks,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  s.t('tap_to_continue'),
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChoicesOverlay() {
    final ch = _runtime.activeChoices!;
    final fontFam = widget.project.resolveDefaultFont().familyName;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xF512172B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2CE8F5), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ch.prompt.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  ch.prompt,
                  style: TextStyle(
                    color: const Color(0xFFFEE761),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    fontFamily: fontFam,
                    fontFamilyFallback: FontService.universalFallbacks,
                  ),
                ),
              ),
            for (int i = 0; i < ch.choices.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF262B44),
                    foregroundColor: Colors.white,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                  onPressed: () => _runtime.chooseOption(i),
                  child: Text(
                    '${i + 1}. ${ch.choices[i].label}',
                    style: TextStyle(
                      fontFamily: fontFam,
                      fontFamilyFallback: FontService.universalFallbacks,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOverOverlay(AppStrings s) {
    return Container(
      color: Colors.black.withValues(alpha: 0.7),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.t('game_over'),
              style: const TextStyle(
                color: Color(0xFFFF0044),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () =>
                  _runtime.reset(initialSceneId: widget.initialSceneId),
              icon: const Icon(Icons.replay),
              label: Text(s.t('restart')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPortraitLayout(AppStrings s) {
    return Column(
      children: [
        _buildTopBar(s),
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _buildViewport(s),
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF141829),
              border: Border(top: BorderSide(color: Color(0xFF2A3150))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildDpad(btnSize: 54),
                _buildActionButtons(size: 64),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(AppStrings s) {
    return Column(
      children: [
        _buildTopBar(s, compact: true),
        Expanded(
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _buildDpad(btnSize: 48),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _buildViewport(s),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _buildActionButtons(size: 56),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDpad({required double btnSize}) {
    Widget dirBtn(IconData icon, void Function(bool) onChanged, bool active) {
      return Listener(
        onPointerDown: (_) => onChanged(true),
        onPointerUp: (_) => onChanged(false),
        onPointerCancel: (_) => onChanged(false),
        child: Container(
          width: btnSize,
          height: btnSize,
          decoration: BoxDecoration(
            color: active ? const Color(0xFF0099DB) : const Color(0xFF262B44),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? Colors.white : const Color(0xFF4B577B),
              width: 2,
            ),
          ),
          child: Icon(icon, color: Colors.white, size: btnSize * 0.52),
        ),
      );
    }

    return SizedBox(
      width: btnSize * 3 + 8,
      height: btnSize * 3 + 8,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          dirBtn(
            Icons.keyboard_arrow_up,
            (v) => _runtime.inputUp = v,
            _runtime.inputUp,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              dirBtn(
                Icons.keyboard_arrow_left,
                (v) => _runtime.inputLeft = v,
                _runtime.inputLeft,
              ),
              SizedBox(width: btnSize + 4),
              dirBtn(
                Icons.keyboard_arrow_right,
                (v) => _runtime.inputRight = v,
                _runtime.inputRight,
              ),
            ],
          ),
          const SizedBox(height: 4),
          dirBtn(
            Icons.keyboard_arrow_down,
            (v) => _runtime.inputDown = v,
            _runtime.inputDown,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons({required double size}) {
    final isPlatformer =
        _runtime.currentScene.mechanics.movementMode == MovementMode.sideScroll;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 26),
          child: Listener(
            onPointerDown: (_) => _runtime.pressB(),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFEAE34),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3)),
                ],
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('B',
                      style: TextStyle(
                          color: Color(0xFF181425),
                          fontWeight: FontWeight.bold,
                          fontSize: 20)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Padding(
          padding: const EdgeInsets.only(bottom: 26),
          child: Listener(
            onPointerDown: (_) => _runtime.pressA(),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE43B44),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3)),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('A',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 20)),
                  Text(
                    isPlatformer ? 'JUMP' : 'ACT',
                    style: const TextStyle(color: Colors.white70, fontSize: 9),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
