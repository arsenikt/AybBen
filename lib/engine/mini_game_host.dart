import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/audio/sfx.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/art_icon.dart';
import '../core/widgets/game_image.dart';
import '../core/widgets/glass.dart';
import '../core/widgets/juice.dart';
import '../features/meta/player_state.dart';
import 'difficulty.dart';
import 'mini_game_controller.dart';
import 'mini_game_level.dart';
import 'mini_game_registry.dart';
import '../core/l10n/l10n.dart';

/// Wraps any mini-game with the shared chrome: background art, title, score,
/// combo, countdown bar, intro/pause/result overlays and all the juice
/// (shake, floating points, combo banner, confetti).
class MiniGameHost extends StatefulWidget {
  const MiniGameHost({
    super.key,
    required this.level,
    required this.feedIndex,
    required this.active,
    required this.completed,
    required this.onResult,
    required this.onNext,
    required this.onSkip,
    this.difficulty = Difficulty.standard,
    this.skipLabel,
    this.topInset = 64,
    this.swipeHint = true,
  });

  final MiniGameLevel level;
  final int feedIndex;

  /// Is this the page currently on screen.
  final bool active;

  /// Was this page already completed earlier (replay = no rewards).
  final bool completed;

  final RewardSummary Function(GameResult result, bool replay) onResult;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  /// Timer pressure for this player — see [Difficulty.forProgress].
  final Difficulty difficulty;

  /// Label of the secondary button after a loss.
  final String? skipLabel;

  /// Space reserved for the feed's top bar.
  final double topInset;

  /// Whether a completed page invites to swipe on (only the feed can be swiped).
  final bool swipeHint;

  @override
  State<MiniGameHost> createState() => _MiniGameHostState();
}

class _FloatText {
  _FloatText(this.id, this.text, this.color, this.dx);

  final int id;
  final String text;
  final Color color;
  final double dx;
}

class _MiniGameHostState extends State<MiniGameHost> with TickerProviderStateMixin, WidgetsBindingObserver {
  late MiniGameController _controller;
  StreamSubscription<GameEvent>? _sub;
  final _shake = ShakeController();

  int _attempt = 0;
  final List<_FloatText> _floats = [];
  int _floatId = 0;
  String? _banner;
  int _bannerId = 0;
  int? _confettiId;
  RewardSummary? _reward;
  bool _replay = false;

  late final AnimationController _autoNext;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _autoNext = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onNext();
    });
    _replay = widget.completed;
    _createController();
  }

  void _createController() {
    _controller = MiniGameController(
      level: widget.level,
      seed: widget.feedIndex * 31 + _attempt,
      vsync: this,
      difficulty: widget.difficulty,
    );
    _controller.addListener(_onControllerChanged);
    _sub = _controller.events.listen(_onEvent);
  }

  void _disposeController({bool deferred = false}) {
    _sub?.cancel();
    final old = _controller..removeListener(_onControllerChanged);
    old.pause();
    if (deferred) {
      // The old game widget still holds it until the next frame is built.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    } else {
      old.dispose();
    }
  }

  @override
  void didUpdateWidget(MiniGameHost old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active) {
      _controller.pause();
      _autoNext.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _controller.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
    _autoNext.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _onEvent(GameEvent e) {
    if (!mounted) return;
    switch (e) {
      case CorrectEvent(:final points):
        _float('+$points', AppColors.gold);
      case WrongEvent():
        _shake.shake();
        _float('✗', AppColors.danger);
      case ComboEvent(:final label):
        setState(() {
          _banner = label;
          _bannerId++;
        });
      case FreezeEvent(:final seconds):
        _float(tr('❄ ${seconds.toStringAsFixed(0)}с', '❄ ${seconds.toStringAsFixed(0)}s'), AppColors.ice);
      case ToastEvent(:final text):
        _float(text, AppColors.apricotLight);
      case FinishedEvent(:final result):
        _onFinished(result);
    }
  }

  void _float(String text, Color color) {
    final f = _FloatText(_floatId++, text, color, (math.Random().nextDouble() - .5) * 120);
    setState(() => _floats.add(f));
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _floats.remove(f));
    });
  }

  void _onFinished(GameResult result) {
    final reward = widget.onResult(result, _replay);
    setState(() {
      _reward = reward;
      if (result.won) _confettiId = _attempt;
    });
    if (result.won) {
      if (reward.coins > 0) {
        Future.delayed(const Duration(milliseconds: 500), () => SfxService.instance.play(Sfx.coin));
      }
      _autoNext.forward(from: 0);
    }
  }

  void _retry() {
    setState(() {
      _disposeController(deferred: true);
      _attempt++;
      _reward = null;
      _confettiId = null;
      _banner = null;
      _floats.clear();
      _createController();
    });
    _controller.start();
  }

  void _replayCompleted() {
    _replay = true;
    _retry();
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    final status = _controller.status;
    final pad = MediaQuery.paddingOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        GameImage(level.background, kind: PlaceholderKind.background, palette: level.palette),
        const _Scrim(),
        Padding(
          padding: EdgeInsets.only(top: pad.top + widget.topInset, bottom: pad.bottom),
          child: Column(
            children: [
              _Header(level: level),
              const SizedBox(height: 10),
              _Hud(controller: _controller, onPause: _controller.pause),
              const SizedBox(height: 8),
              Expanded(
                child: Shake(
                  controller: _shake,
                  child: KeyedSubtree(key: ValueKey(_attempt), child: MiniGameRegistry.build(level, _controller)),
                ),
              ),
            ],
          ),
        ),
        _FrostOverlay(freezeLeft: _controller.freezeLeft),
        IgnorePointer(
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (final f in _floats)
                Positioned(
                  key: ValueKey(f.id),
                  top: MediaQuery.sizeOf(context).height * .42,
                  left: 0,
                  right: 0,
                  child: Transform.translate(
                    offset: Offset(f.dx, 0),
                    child: Text(
                          f.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: f.color,
                            shadows: kTextShadow,
                          ),
                        )
                        .animate()
                        .moveY(begin: 0, end: -90, duration: 850.ms, curve: Curves.easeOut)
                        .fadeOut(delay: 450.ms, duration: 400.ms),
                  ),
                ),
              if (_banner != null)
                Positioned(
                  key: ValueKey('banner$_bannerId'),
                  top: MediaQuery.sizeOf(context).height * .3,
                  child: _ComboBanner(text: _banner!),
                ),
            ],
          ),
        ),
        if (status == GameStatus.ready)
          _IntroOverlay(
            swipeHint: widget.swipeHint,
            level: level,
            controller: _controller,
            completed: widget.completed,
            onStart: widget.completed ? _replayCompleted : _controller.start,
          ),
        if (status == GameStatus.paused) _PauseOverlay(onResume: _controller.resume),
        if (_controller.isOver && _controller.result != null)
          _ResultOverlay(
            level: level,
            result: _controller.result!,
            reward: _reward ?? const RewardSummary(coins: 0),
            replay: _replay,
            autoNext: _autoNext,
            onNext: widget.onNext,
            onRetry: _retry,
            onSkip: widget.onSkip,
            skipLabel: widget.skipLabel ?? tr('Пропустить', 'Skip'),
          ),
        if (_confettiId != null) ConfettiBurst(key: ValueKey('confetti$_confettiId')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

/// Wash over the scene: dense behind the header and the bottom controls, light over the play field.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = p.isDark ? const [.78, .4, .22, .8] : const [.82, .5, .3, .82];
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (final v in a) p.scrim.withValues(alpha: v)],
            stops: const [0, .3, .6, 1],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.level});

  final MiniGameLevel level;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    // The title card sits on glass: the scenes behind it are busy (lanterns, grapes, crowds).
    return Glass(
      strong: true,
      radius: 22,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(color: AppColors.pomegranate, borderRadius: BorderRadius.circular(20)),
            child: Text(
              level.topic,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            level.title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: pal.text, height: 1.15),
          ),
          if (level.subtitle.isNotEmpty)
            Text(
              level.subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: pal.accent),
            ),
        ],
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.controller, required this.onPause});

  final MiniGameController controller;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _Pill(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star_rounded, color: AppColors.gold, size: 20),
                const SizedBox(width: 4),
                Text('${c.score}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: pal.text)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: _Pill(
              key: ValueKey(c.multiplier),
              color: c.multiplier > 1 ? AppColors.apricot : null,
              child: Text(
                'x${c.multiplier}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: c.multiplier > 1 ? AppColors.ink : pal.text,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _TimerBar(controller: c)),
          const SizedBox(width: 6),
          IconButton(
            onPressed: c.isPlaying ? onPause : null,
            tooltip: tr('Пауза', 'Pause'),
            icon: const Icon(Icons.pause_rounded, size: 24),
            color: pal.text,
            style: IconButton.styleFrom(backgroundColor: pal.glassStrong, side: BorderSide(color: pal.outline)),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color ?? pal.glassStrong,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.outline),
      ),
      child: child,
    );
  }
}

class _TimerBar extends StatelessWidget {
  const _TimerBar({required this.controller});

  final MiniGameController controller;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    if (controller.untimed) {
      return Container(
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: pal.glassStrong,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: pal.outline),
        ),
        child: Text(tr('∞  без спешки', '∞  no rush'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: pal.success)),
      );
    }
    return ValueListenableBuilder<double>(
      valueListenable: controller.freezeLeft,
      builder:
          (context, freeze, _) => ValueListenableBuilder<double>(
            valueListenable: controller.timeLeft,
            builder: (context, t, _) {
              final f = controller.timeFraction;
              final frozen = freeze > 0;
              final color =
                  frozen
                      ? AppColors.ice
                      : f > .5
                      ? AppColors.mint
                      : f > .25
                      ? AppColors.gold
                      : AppColors.danger;
              return Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 24,
                    decoration: BoxDecoration(
                      color: pal.glassStrong,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: pal.outline),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: f,
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [BoxShadow(color: color.withValues(alpha: .6), blurRadius: 8)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    frozen ? '❄ ${t.toStringAsFixed(1)}' : t.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: pal.text,
                      shadows: pal.textShadow,
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _FrostOverlay extends StatelessWidget {
  const _FrostOverlay({required this.freezeLeft});

  final ValueListenable<double> freezeLeft;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: freezeLeft,
        builder:
            (context, v, _) => AnimatedOpacity(
              opacity: v > 0 ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 1.1,
                    colors: [Colors.transparent, Color(0x668BE3FF), Color(0xCCBFF3FF)],
                    stops: [.55, .85, 1],
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

class _ComboBanner extends StatelessWidget {
  const _ComboBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
          text,
          style: const TextStyle(
            fontSize: 38,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            color: AppColors.gold,
            shadows: [
              Shadow(color: AppColors.pomegranate, offset: Offset(3, 3)),
              Shadow(color: Colors.black54, blurRadius: 12),
            ],
          ),
        )
        .animate()
        .scaleXY(begin: .3, end: 1.1, duration: 260.ms, curve: Curves.easeOutBack)
        .then()
        .scaleXY(end: .95, duration: 120.ms)
        .shimmer(duration: 500.ms, color: Colors.white)
        .then(delay: 500.ms)
        .fadeOut(duration: 250.ms)
        .moveY(end: -30);
  }
}

// --- Overlays ---------------------------------------------------------------

class _Blur extends StatelessWidget {
  const _Blur({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: ColoredBox(
            color: pal.scrim.withValues(alpha: pal.isDark ? .62 : .74),
            child: SafeArea(child: Center(child: child)),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 200.ms);
  }
}

class _IntroOverlay extends StatelessWidget {
  const _IntroOverlay({required this.level, required this.controller, required this.completed, required this.onStart, required this.swipeHint});

  final bool swipeHint;
  final MiniGameLevel level;
  final MiniGameController controller;
  final bool completed;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return _Blur(
      onTap: completed ? null : onStart,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold, width: 3),
                boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: .5), blurRadius: 30)],
              ),
              child: ClipOval(
                child: GameImage(
                  level.host,
                  kind: PlaceholderKind.character,
                  emoji: level.hostEmoji,
                  label: level.hostName,
                ),
              ),
            ).animate().scaleXY(begin: .6, end: 1, duration: 400.ms, curve: Curves.easeOutBack),
            const SizedBox(height: 16),
            Text(level.topic, style: TextStyle(color: pal.accentWarm, fontWeight: FontWeight.w800)),
            Text(
              level.title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: pal.text),
            ),
            const SizedBox(height: 12),
            Text(
              level.howTo,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: pal.textMuted, height: 1.35),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconLabel(
                  controller.untimed ? 'ico_calm' : 'ico_timer',
                  controller.untimed ? tr('Без таймера', 'No timer') : tr('${controller.timeLimit.toStringAsFixed(0)} сек', '${controller.timeLimit.toStringAsFixed(0)} sec'),
                  size: 24,
                  style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700),
                ),
                Text('   ·   ', style: TextStyle(color: pal.textFaint)),
                const CoinIcon(size: 20),
                Text(' ${level.reward}+', style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 8),
            _DifficultyChip(difficulty: controller.difficulty),
            const SizedBox(height: 28),
            if (completed) ...[
              Text(tr('✓ Пройдено', '✓ Completed'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: pal.success)),
              const SizedBox(height: 14),
              JuicyButton(label: tr('Сыграть ещё (тренировка)', 'Play again (practice)'), icon: Icons.replay_rounded, onTap: onStart, fontSize: 17),
              if (swipeHint) const SizedBox(height: 18),
              if (swipeHint) Text(
                tr('Свайпни вверх ↑', 'Swipe up ↑'),
                style: TextStyle(color: pal.textMuted, fontSize: 16, fontWeight: FontWeight.w600),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 0, end: -8, duration: 600.ms),
            ] else
              Text(
                tr('Тапни, чтобы начать', 'Tap to start'),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: pal.accent),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.08, duration: 700.ms),
          ],
        ),
      ),
    );
  }
}

class _DifficultyChip extends StatelessWidget {
  const _DifficultyChip({required this.difficulty});

  final Difficulty difficulty;

  @override
  Widget build(BuildContext context) {
    final text = difficulty.assisted ? tr('🤝 Облегчённо: больше времени', '🤝 Assisted: extra time') : tr('Уровень сложности: ${difficulty.label}', 'Difficulty: ${difficulty.label}');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: (difficulty.assisted ? AppColors.mintDeep : AppColors.dusk).withValues(alpha: .9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return _Blur(
      onTap: onResume,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr('Пауза', 'Paused'), style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: context.pal.text)),
          const SizedBox(height: 20),
          JuicyButton(label: tr('Продолжить', 'Resume'), icon: Icons.play_arrow_rounded, onTap: onResume),
        ],
      ),
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({
    required this.level,
    required this.result,
    required this.reward,
    required this.replay,
    required this.autoNext,
    required this.onNext,
    required this.onRetry,
    required this.onSkip,
    required this.skipLabel,
  });

  final MiniGameLevel level;
  final String skipLabel;
  final GameResult result;
  final RewardSummary reward;
  final bool replay;
  final AnimationController autoNext;
  final VoidCallback onNext;
  final VoidCallback onRetry;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final won = result.won;
    final pal = context.pal;
    return _Blur(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (won)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      Icons.star_rounded,
                      size: i == 1 ? 76 : 60,
                      color: i < result.stars ? AppColors.gold : pal.track,
                    ).animate().scaleXY(
                      begin: 0,
                      end: 1,
                      delay: (150 * i + 200).ms,
                      duration: 350.ms,
                      curve: Curves.easeOutBack,
                    ),
                ],
              ),
            Text(
              won ? (result.stars == 3 ? tr('Идеально! Ապրե՛ս!', 'Perfect! Ապրե՛ս!') : tr('Победа!', 'You win!')) : (result.reason ?? tr('Не вышло', 'Not this time')),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: won ? pal.accent : pal.accentWarm),
            ).animate().fadeIn().scaleXY(begin: .8, end: 1),
            const SizedBox(height: 10),
            Text(
              tr('Очки: ${result.score}   ·   Лучшее комбо: x${result.bestCombo}', 'Score: ${result.score}   ·   Best combo: x${result.bestCombo}'),
              style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700),
            ),
            if (won && reward.coins > 0) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinIcon(size: 34),
                  const SizedBox(width: 8),
                  Text(
                    '+${reward.coins}',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: pal.accent),
                  ),
                ],
              ).animate().fadeIn(delay: 500.ms).moveY(begin: 20, end: 0).then().shake(hz: 4, duration: 400.ms),
            ],
            if (won && reward.xp > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  tr('+${reward.xp} XP${reward.coins == 0 ? '  ·  тренировка' : ''}', '+${reward.xp} XP${reward.coins == 0 ? '  ·  practice' : ''}'),
                  style: TextStyle(
                    color: pal.isDark ? AppColors.ice : const Color(0xFF2A70A8),
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ).animate().fadeIn(delay: 650.ms),
            if (won && replay && reward.xp == 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr('Тренировка — без награды', 'Practice run, no reward'), style: TextStyle(color: pal.textMuted)),
              ),
            if (reward.newMeme != null) ...[
              const SizedBox(height: 16),
              _NewMemeChip(emoji: reward.newMeme!.emoji, text: reward.newMeme!.armenian),
            ],
            if (reward.dailyCompleted) ...[
              const SizedBox(height: 10),
              IconLabel(
                'ico_gift',
                tr('Daily Challenge выполнен! Забери сундук в меню', 'Daily Challenge done! Grab your chest in the menu'),
                size: 26,
                maxLines: 2,
                style: TextStyle(color: pal.success, fontWeight: FontWeight.w800),
              ),
            ],
            if (won && level.funFact != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: pal.glassStrong,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.goldDeep.withValues(alpha: .5)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ArtIcon('ico_bulb', size: 30, fallback: '💡'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(level.funFact!, style: TextStyle(fontSize: 15, height: 1.35, color: pal.text)),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 700.ms),
            ],
            if (!won)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  tr('🤝 Следующая попытка будет спокойнее — больше времени', '🤝 The next try will be calmer, with more time'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.success, fontWeight: FontWeight.w700),
                ),
              ),
            const SizedBox(height: 26),
            if (won)
              _NextButton(autoNext: autoNext, onTap: onNext)
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  JuicyButton(label: tr('Ещё раз', 'Try again'), icon: Icons.replay_rounded, onTap: onRetry),
                  const SizedBox(width: 12),
                  JuicyButton(
                    label: skipLabel,
                    onTap: onSkip,
                    gradient: const LinearGradient(colors: [Color(0xFF8A7A9E), Color(0xFF5B4B6E)]),
                    shadow: const Color(0xFF3A2D4A),
                    textColor: Colors.white,
                    fontSize: 16,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _NewMemeChip extends StatelessWidget {
  const _NewMemeChip({required this.emoji, required this.text});

  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFF8FB1), Color(0xFFF59E4C)]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Новый мемасик!', 'New meme!'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.plum)),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 800.ms).scaleXY(begin: .5, end: 1, curve: Curves.elasticOut, duration: 800.ms);
  }
}

class _NextButton extends StatelessWidget {
  const _NextButton({required this.autoNext, required this.onTap});

  final AnimationController autoNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        JuicyButton(
          label: tr('Дальше', 'Next'),
          icon: Icons.keyboard_double_arrow_up_rounded,
          onTap: onTap,
          gradient: AppGradients.mint,
          shadow: AppColors.mintDeep,
          textColor: Colors.white,
        ),
        const SizedBox(width: 12),
        SizedBox.square(
          dimension: 34,
          child: AnimatedBuilder(
            animation: autoNext,
            builder:
                (context, _) => CircularProgressIndicator(
                  value: autoNext.value,
                  strokeWidth: 4,
                  color: AppColors.mint,
                  backgroundColor: context.pal.track,
                ),
          ),
        ),
      ],
    );
  }
}
