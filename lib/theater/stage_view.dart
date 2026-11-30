import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/l10n/l10n.dart';
import 'play.dart';

/// Как показывать сцену.
enum StageMode {
  /// В приложении: слова можно нажать и услышать.
  app,

  /// Кадр Reels 9:16: адрес сайта и безопасные зоны Instagram.
  reel,
}

const kReelUrl = 'aybben.doepic.ai';
const kStageGold = Color(0xFFF7C948);
const kStageNight = Color(0xFF1E1230);

/// Секунд на одну букву, когда слово проступает.
const kLetterStep = .13;

/// Рисует один бит в момент времени [t]. Чистая функция от входных данных, без своих таймеров,
/// поэтому один и тот же кадр получается и в игре, и при рендере видео.
class StageView extends StatelessWidget {
  const StageView({
    super.key,
    required this.beat,
    required this.t,
    this.dur,
    this.mode = StageMode.app,
    this.topOverride,
    this.bottomOverride,
    this.overlay,
    this.onWordTap,
  });

  final PlayBeat beat;
  final double t;

  /// Фактическая длительность бита (в Reels может быть длиннее сценарной).
  final double? dur;
  final StageMode mode;
  final String? topOverride;
  final String? bottomOverride;

  /// Дополнительный слой поверх сцены (карточки выбора).
  final Widget? overlay;
  final void Function(PlayWord word)? onWordTap;

  bool get _reel => mode == StageMode.reel;

  @override
  Widget build(BuildContext context) {
    final length = dur ?? beat.dur;
    final f = length <= 0 ? 1.0 : (t / length).clamp(0.0, 1.0);
    final cam = beat.cam.lerp(beat.camTo, ease('inOut', f));
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final top = topOverride ?? beat.top.text;
        final bottom = bottomOverride ?? beat.bottom.text;
        Widget background(String key) => Transform(
          alignment: Alignment.center,
          transform:
              Matrix4.identity()
                ..translate((cam.x - .5) * w, (cam.y - .5) * h)
                ..scale(cam.s, cam.s),
          child: asset(key, fit: BoxFit.cover),
        );
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: kStageNight),
              if (beat.bg != null) background(beat.bg!),
              if (beat.bgTo != null)
                Opacity(
                  opacity: ease('inOut', ((t - beat.bgAt) / beat.bgFade).clamp(0.0, 1.0)),
                  child: background(beat.bgTo!),
                ),
              // Затемнение под подписи — под актёрами, чтобы они оставались яркими.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xCC140B22), Color(0x00140B22), Color(0x00140B22), Color(0xD9140B22)],
                    stops: [0, .36, .62, 1],
                  ),
                ),
              ),
              for (final l in beat.layers)
                if (l.word == null) _layer(l, w, h),
              if (beat.fx != null) IgnorePointer(child: CustomPaint(painter: _FxPainter(beat.fx!, t))),
              // Слова всегда поверх спрайтов.
              for (final l in beat.layers)
                if (l.word != null) _layer(l, w, h),
              if (top.isNotEmpty)
                Positioned(
                  left: w * (_reel ? .08 : .06),
                  right: w * (_reel ? .08 : .06),
                  top: h * (_reel ? .125 : .075),
                  child: IgnorePointer(child: _caption(top, w * (beat.big ? .088 : .062), 0)),
                ),
              if (bottom.isNotEmpty)
                Positioned(
                  left: w * (_reel ? .09 : .06),
                  right: w * (_reel ? .13 : .06),
                  bottom: h * (_reel ? .2 : .09),
                  child: IgnorePointer(child: _caption(bottom, w * .048, .5)),
                ),
              if (_reel)
                Positioned(
                  top: h * .075,
                  left: 0,
                  right: 0,
                  child: Text(
                    kReelUrl,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: kStageGold,
                      fontWeight: FontWeight.w800,
                      fontSize: w * .034,
                      shadows: const [Shadow(blurRadius: 8, color: Colors.black)],
                    ),
                  ),
                ),
              if (overlay != null) overlay!,
            ],
          ),
        );
      },
    );
  }

  Widget _layer(StageLayer l, double w, double h) {
    final p = l.poseAt(t);
    final bob = switch (l.loop) {
      'bob' => Offset(0, math.sin(t * 3.2) * h * .006),
      'float' => Offset(math.sin(t * 1.3) * w * .006, math.sin(t * 1.9) * h * .008),
      _ => Offset.zero,
    };
    final extraScale = l.loop == 'pulse' ? 1 + math.sin(t * 4) * .035 : 1.0;
    final extraRot = switch (l.loop) {
      'sway' => math.sin(t * 2.2) * .04,
      'spin' => t * 2.4,
      _ => 0.0,
    };
    final width = w * l.w * p.s * extraScale;
    final word = l.word;
    final height = word == null ? width : width * .62;
    var child =
        word != null
            ? FittedBox(
              child: WordCard(word: word, since: t - l.sayAt, meaningAt: l.meaningAt),
            )
            : l.img != null
            ? asset(l.img!, fit: BoxFit.contain, emoji: l.emoji)
            : FittedBox(child: Text(l.emoji ?? '❔'));
    if (word != null && onWordTap != null) {
      child = GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onWordTap!(word), child: child);
    }
    final opacity = p.o.clamp(0.0, 1.0);
    return Positioned(
      left: p.x * w - width / 2 + bob.dx,
      top: p.y * h - height / 2 + bob.dy,
      width: width,
      height: height,
      child: IgnorePointer(
        ignoring: word == null || opacity < .5,
        child: Opacity(
          opacity: opacity,
          child: Transform.rotate(angle: p.r * math.pi / 180 + extraRot, child: Transform.flip(flipX: l.flip, child: child)),
        ),
      ),
    );
  }

  /// Подпись появляется с задержкой [delay] (сек): плавно и с небольшим подъёмом.
  Widget _caption(String text, double size, double delay) {
    // Первый кадр ролика — обложка и крючок: текст виден сразу.
    final k = ((t + .3 - delay) / .45).clamp(0.0, 1.0);
    final e = ease('out', k);
    return Opacity(opacity: e, child: Transform.translate(offset: Offset(0, (1 - e) * size * .6), child: RichCaption(text, size: size)));
  }

  static Widget asset(String key, {BoxFit fit = BoxFit.contain, String? emoji}) => Image.asset(
    'assets/$key.webp',
    fit: fit,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => emoji == null ? const SizedBox.shrink() : FittedBox(child: Text(emoji)),
  );
}

/// Армянское слово-актёр: пергамент, буквы проступают по одной, затем чтение латиницей и перевод.
class WordCard extends StatelessWidget {
  const WordCard({super.key, required this.word, required this.since, required this.meaningAt});

  final PlayWord word;

  /// Секунды с момента появления слова (отрицательные — ещё не появилось).
  final double since;
  final double meaningAt;

  @override
  Widget build(BuildContext context) {
    final letters = word.hy.characters.toList();
    final shown = ease('out', (since / .3).clamp(0.0, 1.0));
    final meaning = ((since - meaningAt) / .35).clamp(0.0, 1.0);
    return Opacity(
      opacity: shown,
      child: Transform.scale(
        scale: .85 + .15 * ease('back', shown),
        child: Container(
          width: 300,
          height: 186,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFF6EA), Color(0xFFF3D9C8)],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFD4962A), width: 4),
            boxShadow: const [BoxShadow(blurRadius: 22, color: Color(0x99000000), offset: Offset(0, 8))],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        for (var i = 0; i < letters.length; i++)
                          TextSpan(
                            text: letters[i],
                            style: TextStyle(
                              color: Color.lerp(
                                const Color(0x222A1838),
                                since - i * kLetterStep < .4 ? const Color(0xFFC8323C) : const Color(0xFF2A1838),
                                ((since - i * kLetterStep) / .15).clamp(0.0, 1.0),
                              ),
                            ),
                          ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 70, fontWeight: FontWeight.w900, height: 1.1),
                  ),
                ),
              ),
              Opacity(
                opacity: meaning,
                child: Column(
                  children: [
                    Text(word.tr, style: const TextStyle(color: Color(0xFF8E5A2A), fontSize: 19, fontWeight: FontWeight.w700)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${word.emoji == null ? '' : '${word.emoji} '}${word.meaning.text}',
                        style: const TextStyle(color: Color(0xFF2A1838), fontSize: 25, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Текст с подсветкой `**золотых**` фрагментов и тенью для читаемости на любой картинке.
class RichCaption extends StatelessWidget {
  const RichCaption(this.text, {super.key, required this.size, this.align = TextAlign.center, this.weight = FontWeight.w900});

  final String text;
  final double size;
  final TextAlign align;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final parts = text.split('**');
    final base = TextStyle(
      color: Colors.white,
      fontSize: size,
      height: 1.16,
      fontWeight: weight,
      shadows: const [Shadow(blurRadius: 14, color: Color(0xE6000000)), Shadow(blurRadius: 3, color: Colors.black)],
    );
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < parts.length; i++) TextSpan(text: parts[i], style: i.isOdd ? base.copyWith(color: kStageGold) : base),
        ],
      ),
      textAlign: align,
    );
  }
}

const _kChoiceLetters = {LearnerLang.ru: ['А', 'Б', 'В', 'Г'], LearnerLang.en: ['A', 'B', 'C', 'D']};

String choiceLetter(int i) => _kChoiceLetters[L10n.lang]![i];

class ChoiceCard extends StatelessWidget {
  const ChoiceCard({super.key, required this.index, required this.choice, this.onTap, this.scale = 1, this.mark});

  final int index;
  final PlayChoice choice;
  final VoidCallback? onTap;
  final double scale;

  /// Подсветить как верную версию.
  final bool? mark;

  @override
  Widget build(BuildContext context) {
    final border = mark == true ? const Color(0xFF3CCB7F) : kStageGold;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18 * scale),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14 * scale, vertical: 10 * scale),
          decoration: BoxDecoration(
            color: const Color(0xE61E1230),
            borderRadius: BorderRadius.circular(18 * scale),
            border: Border.all(color: border, width: 2 * scale),
          ),
          child: Row(
            children: [
              Container(
                width: 34 * scale,
                height: 34 * scale,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: border, shape: BoxShape.circle),
                child: Text(
                  choiceLetter(index),
                  style: TextStyle(color: const Color(0xFF2A1A00), fontWeight: FontWeight.w900, fontSize: 17 * scale),
                ),
              ),
              SizedBox(width: 12 * scale),
              Expanded(
                child: Text(
                  choice.label.text,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5 * scale),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Детерминированные частицы (зависят только от времени), чтобы кадры видео совпадали с игрой.
class _FxPainter extends CustomPainter {
  _FxPainter(this.kind, this.t);

  final String kind;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(kind.length * 7919);
    final n = kind == 'stars' ? 60 : 34;
    final color = switch (kind) {
      'embers' => const Color(0xFFFF9A3C),
      'dust' => const Color(0xFFE8D9B5),
      'stars' => Colors.white,
      _ => kStageGold,
    };
    final paint = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    for (var i = 0; i < n; i++) {
      final x0 = rnd.nextDouble(), y0 = rnd.nextDouble(), sp = .02 + rnd.nextDouble() * .05, ph = rnd.nextDouble() * 6;
      final rise = kind == 'dust' ? -sp * .3 : sp;
      final y = (y0 - t * rise) % 1.0;
      final x = x0 + math.sin(t * 1.5 + ph) * .01;
      final twinkle = .35 + .65 * (.5 + .5 * math.sin(t * 3 + ph));
      paint.color = color.withValues(alpha: twinkle * .8);
      canvas.drawCircle(Offset(x * size.width, y * size.height), size.width * (.003 + rnd.nextDouble() * .004), paint);
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => old.t != t || old.kind != kind;
}
