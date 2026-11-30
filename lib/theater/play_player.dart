import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/audio/voice.dart';
import '../core/l10n/l10n.dart';
import 'play.dart';
import 'stage_view.dart';

/// Проигрывает спектакль: биты идут сами, армянские слова звучат, когда выходят на сцену. На бите с
/// выбором сцена замирает, зритель делает ставку, сцена отвечает, и действие продолжается.
class PlayPlayer extends StatefulWidget {
  const PlayPlayer({
    super.key,
    required this.play,
    this.onChoice,
    this.onFinished,
    this.paused = false,
    this.startBeat = 0,
    this.singleBeat = false,
  });

  final Play play;
  final void Function(PlayChoice choice)? onChoice;
  final VoidCallback? onFinished;

  /// Внешняя пауза (меню паузы мини-игры).
  final bool paused;
  final int startBeat;

  /// Режим «Разбор»: один бит по кругу без выбора.
  final bool singleBeat;

  @override
  State<PlayPlayer> createState() => _PlayPlayerState();
}

class _PlayPlayerState extends State<PlayPlayer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late int _beat = widget.startBeat;
  double _t = 0;
  bool _done = false;

  PlayChoice? _picked;
  final _said = <StageLayer>{};

  PlayBeat get _b => widget.play.beats[_beat];

  /// Где бит с выбором замирает в ожидании ответа.
  double get _holdAt => (_b.dur - .4).clamp(.8, _b.dur);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didUpdateWidget(PlayPlayer old) {
    super.didUpdateWidget(old);
    if (widget.paused && !old.paused) VoiceService.instance.stop();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (widget.paused || _done || dt <= 0 || dt > .25) return;
    setState(() {
      // Реакцию на выбор читают в своём темпе: дальше — по нажатию.
      if (_picked != null) return;
      if (_b.isChoice && !widget.singleBeat) {
        _t = (_t + dt).clamp(0, _holdAt);
      } else {
        _t += dt;
      }
      _speak();
      if (_t >= _b.dur) _advance();
    });
  }

  void _speak() {
    for (final l in _b.layers) {
      if (l.word != null && _t >= l.sayAt && l.poseAt(_t).o > .5 && _said.add(l)) {
        VoiceService.instance.auto(l.word!.hy);
      }
    }
  }

  void _advance() {
    _said.clear();
    if (widget.singleBeat) {
      _t = 0;
      return;
    }
    _picked = null;
    if (_beat + 1 >= widget.play.beats.length) {
      _done = true;
      _t = _b.dur;
      _ticker.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFinished?.call();
      });
      return;
    }
    _beat++;
    _t = 0;
  }

  void _pick(PlayChoice c) {
    if (_picked != null) return;
    setState(() => _picked = c);
    widget.onChoice?.call(c);
  }

  /// Нажатие по сцене: пропустить реакцию или перейти к следующему биту.
  void _skip() {
    if (_done || widget.paused || widget.singleBeat) return;
    if (_b.isChoice && _picked == null) {
      setState(() => _t = _holdAt);
      return;
    }
    setState(_advance);
  }

  @override
  void dispose() {
    VoiceService.instance.stop();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.play.beats.length;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: Stack(
        fit: StackFit.expand,
        children: [
          StageView(
            beat: _b,
            t: _t,
            topOverride: _picked != null ? '' : null,
            bottomOverride: _b.isChoice && !widget.singleBeat && _t >= _holdAt - .05 ? '' : null,
            onWordTap: (w) => VoiceService.instance.speak(w.hy),
            overlay: _overlay(),
          ),
          if (!widget.singleBeat)
            Positioned(
              left: 14,
              right: 14,
              top: 8,
              child: Row(
                children: [
                  for (var i = 0; i < total; i++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          color: Colors.white.withValues(alpha: i < _beat ? .9 : .28),
                        ),
                        child:
                            i == _beat
                                ? FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: (_t / _b.dur).clamp(0, 1),
                                  child: const ColoredBox(color: kStageGold),
                                )
                                : null,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget? _overlay() {
    final b = _b;
    if (!b.isChoice || widget.singleBeat) return null;
    if (_t < _holdAt - .05 && _picked == null) return null;
    final picked = _picked;
    return LayoutBuilder(
      builder:
          (context, box) => Align(
            alignment: const Alignment(0, .75),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: box.maxWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child:
                      picked == null
                          ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (b.question.text.isNotEmpty)
                                Padding(padding: const EdgeInsets.only(bottom: 10), child: RichCaption(b.question.text, size: 19)),
                              for (var i = 0; i < b.choices.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: ChoiceCard(index: i, choice: b.choices[i], onTap: () => _pick(b.choices[i])),
                                ),
                            ],
                          )
                          : _Reaction(choice: picked),
                ),
              ),
            ),
          ),
    );
  }
}

class _Reaction extends StatelessWidget {
  const _Reaction({required this.choice});

  final PlayChoice choice;

  @override
  Widget build(BuildContext context) {
    final color = choice.ok ? const Color(0xFF3CCB7F) : kStageGold;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xF21E1230),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
        boxShadow: const [BoxShadow(blurRadius: 24, color: Colors.black54)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            choice.ok ? tr('Верно!', 'Correct!') : tr('Интересная версия', 'Good guess'),
            style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 8),
          RichCaption(choice.react.text, size: 16, weight: FontWeight.w700),
          const SizedBox(height: 10),
          Text(
            tr('нажмите, чтобы продолжить', 'tap to continue'),
            style: TextStyle(color: Colors.white.withValues(alpha: .65), fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
