import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/assets/app_assets.dart';
import '../../core/audio/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/game_image.dart';
import '../../core/widgets/juice.dart';
import '../../engine/mini_game_controller.dart';
import '../../engine/mini_game_level.dart';
import '../../engine/mini_game_registry.dart';

// ---------------------------------------------------------------------------
// Model: a level is a short sequence of "beats" of different kinds.
// ---------------------------------------------------------------------------

sealed class ReactionBeat {
  const ReactionBeat(this.prompt);

  final String prompt;

  static ReactionBeat fromJson(Map<String, dynamic> j) => switch (j['kind']) {
    'choice' => ChoiceBeat.fromJson(j),
    'pop' => PopBeat.fromJson(j),
    'qte' => QteBeat.fromJson(j),
    final k => throw ArgumentError('Unknown beat kind "$k"'),
  };
}

class ChoiceOption {
  ChoiceOption.fromJson(Map<String, dynamic> j)
    : text = j['text'] as String,
      sub = j['sub'] as String?,
      ok = j['ok'] as bool? ?? false;

  final String text;
  final String? sub;
  final bool ok;
}

class ChoiceBeat extends ReactionBeat {
  ChoiceBeat.fromJson(Map<String, dynamic> j)
    : options = (j['options'] as List).cast<Map<String, dynamic>>().map(ChoiceOption.fromJson).toList(),
      super(j['prompt'] as String? ?? '');

  final List<ChoiceOption> options;
}

class PopItem {
  PopItem.fromJson(Map<String, dynamic> j)
    : icon = j['icon'] as String,
      emoji = j['emoji'] as String? ?? '⭐',
      bad = j['bad'] as bool? ?? false;

  final String icon;
  final String emoji;
  final bool bad;
}

class PopBeat extends ReactionBeat {
  PopBeat.fromJson(Map<String, dynamic> j)
    : items = (j['items'] as List).cast<Map<String, dynamic>>().map(PopItem.fromJson).toList(),
      count = (j['count'] as num?)?.toInt() ?? 6,
      window = (j['window'] as num?)?.toDouble() ?? 1.1,
      super(j['prompt'] as String? ?? '');

  final List<PopItem> items;
  final int count;

  /// Seconds each icon stays tappable.
  final double window;
}

class QteBeat extends ReactionBeat {
  QteBeat.fromJson(Map<String, dynamic> j)
    : word = j['word'] as String,
      translit = j['translit'] as String? ?? '',
      window = (j['window'] as num?)?.toDouble() ?? .9,
      super(j['prompt'] as String? ?? '');

  final String word;
  final String translit;
  final double window;
}

class ReactionLevel extends MiniGameLevel {
  ReactionLevel.fromJson(super.json)
    : beats = (json['beats'] as List).cast<Map<String, dynamic>>().map(ReactionBeat.fromJson).toList(),
      minAccuracy = (json['minAccuracy'] as num?)?.toDouble() ?? .5,
      super.fromJson();

  @override
  String get type => 'yerevan_reaction';

  final List<ReactionBeat> beats;
  final double minAccuracy;
}

final yerevanReactionDefinition = MiniGameDefinition<ReactionLevel>(
  type: 'yerevan_reaction',
  displayName: 'Современный Ереван',
  parse: ReactionLevel.fromJson,
  builder: (level, controller) => YerevanReactionGame(level: level, controller: controller),
);

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class YerevanReactionGame extends StatefulWidget {
  const YerevanReactionGame({super.key, required this.level, required this.controller});

  final ReactionLevel level;
  final MiniGameController controller;

  @override
  State<YerevanReactionGame> createState() => _YerevanReactionGameState();
}

class _YerevanReactionGameState extends State<YerevanReactionGame> {
  int _beat = 0;

  MiniGameController get _c => widget.controller;

  void _nextBeat() {
    if (!mounted || _c.isOver) return;
    if (_beat + 1 >= widget.level.beats.length) {
      final total = _c.correct + _c.wrong;
      final acc = total == 0 ? 1.0 : _c.correct / total;
      if (acc >= widget.level.minAccuracy) {
        _c.win();
      } else {
        _c.lose('Слишком мало реакций — ещё разок!');
      }
      return;
    }
    setState(() => _beat++);
  }

  @override
  Widget build(BuildContext context) {
    final beat = widget.level.beats[_beat];
    return Column(
      children: [
        _SpeechBubble(level: widget.level, text: beat.prompt, key: ValueKey('bubble$_beat')),
        const SizedBox(height: 8),
        _BeatDots(count: widget.level.beats.length, current: _beat),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(
              key: ValueKey(_beat),
              child: switch (beat) {
                ChoiceBeat b => _ChoiceView(beat: b, controller: _c, onDone: _nextBeat),
                PopBeat b => _PopView(beat: b, controller: _c, onDone: _nextBeat),
                QteBeat b => _QteView(beat: b, controller: _c, onDone: _nextBeat),
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({super.key, required this.level, required this.text});

  final MiniGameLevel level;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold, width: 2.5)),
            child: ClipOval(child: GameImage(level.host, kind: PlaceholderKind.character, emoji: level.hostEmoji)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                  bottomLeft: Radius.circular(4),
                ),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (level.hostName != null)
                    Text(
                      level.hostName!,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.pomegranate),
                    ),
                  Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.plum)),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 200.ms).slideX(begin: -.08, end: 0);
  }
}

class _BeatDots extends StatelessWidget {
  const _BeatDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i <= current ? AppColors.gold : Colors.white30,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}

// --- Choice ----------------------------------------------------------------

class _ChoiceView extends StatefulWidget {
  const _ChoiceView({required this.beat, required this.controller, required this.onDone});

  final ChoiceBeat beat;
  final MiniGameController controller;
  final VoidCallback onDone;

  @override
  State<_ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends State<_ChoiceView> {
  late final List<ChoiceOption> _options = [...widget.beat.options]..shuffle(widget.controller.random);
  ChoiceOption? _picked;

  void _pick(ChoiceOption o) {
    if (_picked != null || !widget.controller.isPlaying) return;
    setState(() => _picked = o);
    if (o.ok) {
      widget.controller.registerCorrect(base: 20);
    } else {
      widget.controller.registerWrong(timePenalty: 1);
    }
    // Leave the right answer visible for a moment — that's the learning part.
    Future.delayed(Duration(milliseconds: o.ok ? 450 : 900), widget.onDone);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (var i = 0; i < _options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _OptionTile(
                option: _options[i],
                state:
                    _picked == null
                        ? _OptState.idle
                        : _options[i].ok
                        ? _OptState.right
                        : identical(_options[i], _picked)
                        ? _OptState.wrong
                        : _OptState.dim,
                onTap: () => _pick(_options[i]),
              ).animate().fadeIn(delay: (80 * i).ms).slideY(begin: .3, end: 0, delay: (80 * i).ms),
            ),
        ],
      ),
    );
  }
}

enum _OptState { idle, right, wrong, dim }

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.option, required this.state, required this.onTap});

  final ChoiceOption option;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      _OptState.right => (AppColors.mint, Colors.white),
      _OptState.wrong => (AppColors.danger, Colors.white),
      _OptState.dim => (Colors.white.withValues(alpha: .35), AppColors.plum),
      _OptState.idle => (AppColors.cream, AppColors.plum),
    };
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: .7), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 4))],
        ),
        child: Column(
          children: [
            Text(
              option.text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: fg),
            ),
            if (option.sub != null)
              Text(
                option.sub!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: fg.withValues(alpha: .8)),
              ),
          ],
        ),
      ),
    );
  }
}

// --- Pop (tap the icons before they vanish) ---------------------------------

class _PopView extends StatefulWidget {
  const _PopView({required this.beat, required this.controller, required this.onDone});

  final PopBeat beat;
  final MiniGameController controller;
  final VoidCallback onDone;

  @override
  State<_PopView> createState() => _PopViewState();
}

class _ActivePop {
  _ActivePop(this.id, this.item, this.pos);

  final int id;
  final PopItem item;
  final Offset pos; // 0..1 relative
  bool tapped = false;
}

class _PopViewState extends State<_PopView> {
  final List<_ActivePop> _pops = [];
  final List<Timer> _timers = [];
  int _spawned = 0;
  int _nextId = 0;

  MiniGameController get _c => widget.controller;
  math.Random get _rnd => _c.random;

  /// Seconds each icon stays up, stretched for beginners (but kept snappy).
  int get _windowMs => (math.min(_c.scaled(widget.beat.window), widget.beat.window * 1.8) * 1000).round();

  @override
  void initState() {
    super.initState();
    _scheduleSpawn(const Duration(milliseconds: 300));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _after(Duration d, VoidCallback f) => _timers.add(
    Timer(d, () {
      if (mounted) f();
    }),
  );

  void _scheduleSpawn(Duration delay) {
    _after(delay, () {
      if (_c.isOver) return;
      if (!_c.isPlaying) {
        // Paused: try again shortly.
        _scheduleSpawn(const Duration(milliseconds: 200));
        return;
      }
      if (_spawned >= widget.beat.count) {
        _after(Duration(milliseconds: _windowMs), widget.onDone);
        return;
      }
      final item = widget.beat.items[_rnd.nextInt(widget.beat.items.length)];
      final pop = _ActivePop(_nextId++, item, Offset(.12 + _rnd.nextDouble() * .76, .1 + _rnd.nextDouble() * .75));
      setState(() => _pops.add(pop));
      _spawned++;
      _after(Duration(milliseconds: _windowMs), () {
        if (!pop.tapped && !pop.item.bad) {
          _c.combo = 0; // a miss breaks the combo but isn't a "wrong" tap
        }
        setState(() => _pops.remove(pop));
      });
      final gap = (_windowMs * (.45 + _rnd.nextDouble() * .3)).round();
      _scheduleSpawn(Duration(milliseconds: gap));
    });
  }

  void _tap(_ActivePop p) {
    if (p.tapped || !_c.isPlaying) return;
    setState(() => p.tapped = true);
    if (p.item.bad) {
      _c.registerWrong();
    } else {
      _c.registerCorrect();
    }
    _after(const Duration(milliseconds: 220), () => setState(() => _pops.remove(p)));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const size = 78.0;
        return Stack(
          children: [
            for (final p in _pops)
              Positioned(
                key: ValueKey(p.id),
                left: p.pos.dx * (box.maxWidth - size),
                top: p.pos.dy * (box.maxHeight - size),
                width: size,
                height: size,
                child: GestureDetector(onTapDown: (_) => _tap(p), child: _PopBubble(item: p.item, tapped: p.tapped)),
              ),
          ],
        );
      },
    );
  }
}

class _PopBubble extends StatelessWidget {
  const _PopBubble({required this.item, required this.tapped});

  final PopItem item;
  final bool tapped;

  @override
  Widget build(BuildContext context) {
    final ring = item.bad ? AppColors.danger : AppColors.gold;
    final bubble = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: .9),
        border: Border.all(color: ring, width: 3),
        boxShadow: [BoxShadow(color: ring.withValues(alpha: .6), blurRadius: 16)],
      ),
      padding: const EdgeInsets.all(10),
      child: GameImage(AppAssets.pop(item.icon), fit: BoxFit.contain, emoji: item.emoji, shimmer: false),
    );
    if (tapped) {
      return bubble.animate().scaleXY(end: 1.4, duration: 200.ms).fadeOut(duration: 200.ms);
    }
    return bubble.animate().scaleXY(begin: 0, end: 1, duration: 220.ms, curve: Curves.easeOutBack);
  }
}

// --- QTE (hit the exclamation when it lights up) ----------------------------

class _QteView extends StatefulWidget {
  const _QteView({required this.beat, required this.controller, required this.onDone});

  final QteBeat beat;
  final MiniGameController controller;
  final VoidCallback onDone;

  @override
  State<_QteView> createState() => _QteViewState();
}

class _QteViewState extends State<_QteView> {
  bool _lit = false;
  bool _done = false;
  Timer? _timer;
  int _attempts = 0;

  MiniGameController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    final wait = 600 + _c.random.nextInt(1100);
    _timer = Timer(Duration(milliseconds: wait), () {
      if (!mounted || _done) return;
      if (!_c.isPlaying) return _arm();
      setState(() => _lit = true);
      SfxService.instance.play(Sfx.tap);
      final window = math.min(_c.scaled(widget.beat.window), widget.beat.window * 2);
      _timer = Timer(Duration(milliseconds: (window * 1000).round()), () {
        if (!mounted || _done) return;
        // Too slow.
        _c.registerWrong();
        _finish();
      });
    });
  }

  void _press() {
    if (_done || !_c.isPlaying) return;
    if (_lit) {
      _c.registerCorrect(base: 25);
      _c.addBonus(50, '${widget.beat.word} +50');
      _finish();
    } else {
      // Too early: penalty and re-arm (max twice so the beat always ends).
      _c.registerWrong();
      _attempts++;
      if (_attempts >= 2) {
        _finish();
      } else {
        _arm();
      }
    }
  }

  void _finish() {
    _timer?.cancel();
    setState(() {
      _done = true;
      _lit = false;
    });
    Future.delayed(const Duration(milliseconds: 500), widget.onDone);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          _lit ? 'ЖМИ!' : (_done ? '' : 'Жди вспышки…'),
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: _lit ? AppColors.gold : Colors.white70,
            shadows: kTextShadow,
          ),
        ),
        const SizedBox(height: 16),
        GestureDetector(onTapDown: (_) => _press(), child: _QteButton(word: widget.beat.word, lit: _lit)),
        const SizedBox(height: 10),
        Text(
          widget.beat.translit,
          style: const TextStyle(fontSize: 16, color: AppColors.tuffLight, shadows: kTextShadow),
        ),
        const SizedBox(height: 36),
      ],
    );
  }
}

class _QteButton extends StatelessWidget {
  const _QteButton({required this.word, required this.lit});

  final String word;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final btn = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 180,
      height: 180,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors:
              lit
                  ? const [Color(0xFF9FE8FF), Color(0xFF2E7FD9), Color(0xFF1B3F8F)]
                  : const [Color(0xFF5B5B7A), Color(0xFF34324A), Color(0xFF1E1C2E)],
        ),
        border: Border.all(color: lit ? Colors.white : Colors.white24, width: 4),
        boxShadow: [
          BoxShadow(
            color: (lit ? AppColors.ice : Colors.black).withValues(alpha: lit ? .9 : .5),
            blurRadius: lit ? 40 : 12,
            spreadRadius: lit ? 6 : 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AssetAware(
              assetKey: AppAssets.uiQteButton,
              fallback: const SizedBox.shrink(),
              child: Opacity(
                opacity: lit ? 1 : .45,
                child: const GameImage(AppAssets.uiQteButton, fit: BoxFit.contain, shimmer: false),
              ),
            ),
          ),
          Text(
            word,
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: lit ? Colors.white : Colors.white38,
              shadows: kTextShadow,
            ),
          ),
        ],
      ),
    );
    if (!lit) return btn;
    return btn.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.08, duration: 180.ms);
  }
}
