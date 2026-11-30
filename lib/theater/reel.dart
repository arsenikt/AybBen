/// Кадры Reels 1080×1920 из спектакля Театра языка. В приложении не используется (вырезается сборкой):
/// кадры рендерит `tools/reels/render_reel_test.dart`, всё вместе собирает `tools/reels/build.py`.
library;

import 'package:flutter/material.dart';

import '../core/l10n/l10n.dart';
import 'play.dart';
import 'stage_view.dart';

/// Биты, которые попадают в ролик. Биты `appOnly` — развязка, ради которой открывают приложение.
List<PlayBeat> reelBeats(Play p) => [for (final b in p.beats) if (!b.appOnly) b];

/// Сколько секунд в конце бита с выбором отведено карточкам вариантов.
const kChoiceHold = 3.2;

/// Один бит ролика в момент [t]; [dur] посчитан сборщиком по длине озвучки.
class ReelFrame extends StatelessWidget {
  const ReelFrame({super.key, required this.beat, required this.t, required this.dur, this.hook});

  final PlayBeat beat;
  final double t;
  final double dur;

  /// Вариант крючка: заменяет подписи первого бита.
  final ReelHook? hook;

  @override
  Widget build(BuildContext context) {
    final cardsT = t - (dur - kChoiceHold - .6);
    return StageView(
      beat: beat,
      t: t,
      dur: dur,
      mode: StageMode.reel,
      topOverride: hook?.top.text,
      bottomOverride: beat.isChoice && cardsT > 0 ? '' : hook?.bottom.text,
      overlay: beat.isChoice && cardsT > 0 ? _Choices(beat: beat, t: cardsT) : null,
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.beat, required this.t});

  final PlayBeat beat;
  final double t;

  @override
  Widget build(BuildContext context) {
    double appear(double delay) => ease('out', ((t - delay) / .3).clamp(0.0, 1.0));
    final letters = [for (var i = 0; i < beat.choices.length; i++) choiceLetter(i)];
    final head = letters.take(letters.length - 1).join(', ');
    final ask = tr('Пишите **$head или ${letters.last}** 👇', 'Comment **$head or ${letters.last}** 👇');
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(
          children: [
            Positioned(
              left: w * .08,
              right: w * .11,
              bottom: h * .17,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < beat.choices.length; i++)
                    Opacity(
                      opacity: appear(i * .16),
                      child: Transform.translate(
                        offset: Offset(0, (1 - appear(i * .16)) * w * .05),
                        child: Padding(
                          padding: EdgeInsets.only(bottom: w * .022),
                          child: ChoiceCard(index: i, choice: beat.choices[i], scale: w / 360),
                        ),
                      ),
                    ),
                  SizedBox(height: w * .02),
                  Opacity(opacity: appear(.7), child: RichCaption(ask, size: w * .052)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Последний кадр: название приложения, призыв и вопрос для комментариев.
class ReelCta extends StatelessWidget {
  const ReelCta({super.key, required this.play, required this.t});

  final Play play;
  final double t;

  @override
  Widget build(BuildContext context) {
    double appear(double delay) => ease('out', ((t - delay) / .45).clamp(0.0, 1.0));
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            Transform.scale(scale: 1 + t * .02, child: StageView.asset('backgrounds/bg_home', fit: BoxFit.cover)),
            const ColoredBox(color: Color(0xA6140B22)),
            Positioned(
              top: h * .13,
              left: w * .18,
              right: w * .18,
              height: h * .24,
              child: Opacity(opacity: appear(0), child: StageView.asset('ui/ui_logo')),
            ),
            Positioned(
              top: h * .4,
              left: w * .08,
              right: w * .08,
              child: Opacity(
                opacity: appear(.15),
                child: Container(
                  padding: EdgeInsets.all(w * .05),
                  decoration: BoxDecoration(
                    color: const Color(0xDD1E1230),
                    borderRadius: BorderRadius.circular(w * .06),
                    border: Border.all(color: kStageGold, width: 1.5),
                  ),
                  child: Column(
                    children: [
                      RichCaption(play.reel.cta.text, size: w * .062),
                      SizedBox(height: w * .025),
                      RichCaption(
                        tr('бесплатно · офлайн · без рекламы', 'free · offline · no ads'),
                        size: w * .04,
                        weight: FontWeight.w700,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: h * .665,
              left: 0,
              right: 0,
              child: Center(
                child: Transform.scale(
                  scale: .9 + .1 * appear(.35),
                  child: Opacity(
                    opacity: appear(.35),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: w * .07, vertical: w * .028),
                      decoration: BoxDecoration(color: kStageGold, borderRadius: BorderRadius.circular(w)),
                      child: Text(
                        kReelUrl,
                        style: TextStyle(color: const Color(0xFF2A1A00), fontWeight: FontWeight.w900, fontSize: w * .062),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: h * .755,
              left: w * .09,
              right: w * .12,
              child: Opacity(opacity: appear(.8), child: RichCaption(play.reel.ask.text, size: w * .052)),
            ),
          ],
        );
      },
    );
  }
}
