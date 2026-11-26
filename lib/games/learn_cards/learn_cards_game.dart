import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/speak_button.dart';
import '../../engine/mini_game_controller.dart';
import '../../engine/mini_game_level.dart';
import '../../engine/mini_game_registry.dart';
import '../../core/l10n/l10n.dart';

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

/// One flashcard: either a word/phrase/letter to learn or a short rule.
class StudyCard {
  StudyCard.fromJson(Map<String, dynamic> j)
    : isNote = j['kind'] == 'note',
      hy = j['hy'] as String? ?? '',
      tr = j['tr'] as String? ?? '',
      ru = j['ru'] as String? ?? '',
      emoji = j['e'] as String?,
      title = j['title'] as String?,
      text = j['text'] as String? ?? '';

  final bool isNote;
  final String hy;
  final String tr;
  final String ru;
  final String? emoji;

  /// Note cards only.
  final String? title;
  final String text;
}

/// "Знакомство": the player first *sees* the new material (no timer), and
/// every few cards answers a quick check about what was just shown.
class LearnCardsLevel extends MiniGameLevel {
  LearnCardsLevel.fromJson(super.json)
    : cards = (json['cards'] as List).cast<Map<String, dynamic>>().map(StudyCard.fromJson).toList(),
      checkEvery = (json['checkEvery'] as num?)?.toInt() ?? 3,
      checkPrompt = json['checkPrompt'] as String? ?? tr('Что значит «%s»?', 'What does “%s” mean?'),
      super.fromJson();

  @override
  String get type => 'learn_cards';

  final List<StudyCard> cards;
  final int checkEvery;

  /// `%s` is replaced by the Armenian side of the card.
  final String checkPrompt;
}

final learnCardsDefinition = MiniGameDefinition<LearnCardsLevel>(
  type: 'learn_cards',
  name: const L('Новые слова', 'New words'),
  parse: LearnCardsLevel.fromJson,
  builder: (level, controller) => LearnCardsGame(level: level, controller: controller),
);

sealed class LearnStep {}

class CardStep extends LearnStep {
  CardStep(this.card);

  final StudyCard card;
}

class CheckStep extends LearnStep {
  CheckStep(this.target, this.options, this.prompt);

  final StudyCard target;

  /// Russian answers, shuffled; the right one is `target.ru`.
  final List<String> options;
  final String prompt;
}

/// Cards in order, with a check after every [LearnCardsLevel.checkEvery]
/// word cards about one of them.
List<LearnStep> buildLearnSteps(LearnCardsLevel level, math.Random rnd) {
  final words = level.cards.where((c) => !c.isNote).toList();
  final steps = <LearnStep>[];
  final group = <StudyCard>[];

  void check() {
    if (group.isEmpty || words.length < 2) return;
    final target = group[rnd.nextInt(group.length)];
    final others = words.where((w) => w.ru != target.ru).map((w) => w.ru).toSet().toList()..shuffle(rnd);
    final options = [target.ru, ...others.take(2)]..shuffle(rnd);
    steps.add(CheckStep(target, options, level.checkPrompt.replaceAll('%s', target.hy)));
    group.clear();
  }

  for (final c in level.cards) {
    steps.add(CardStep(c));
    if (c.isNote) continue;
    group.add(c);
    if (group.length >= level.checkEvery) check();
  }
  check();
  return steps;
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class LearnCardsGame extends StatefulWidget {
  const LearnCardsGame({super.key, required this.level, required this.controller});

  final LearnCardsLevel level;
  final MiniGameController controller;

  @override
  State<LearnCardsGame> createState() => _LearnCardsGameState();
}

class _LearnCardsGameState extends State<LearnCardsGame> {
  late final List<LearnStep> _steps = buildLearnSteps(widget.level, widget.controller.random);
  int _index = 0;
  String? _picked;

  MiniGameController get _c => widget.controller;

  void _next() {
    if (!_c.isPlaying) return;
    SfxService.instance.play(Sfx.tap);
    if (_index + 1 >= _steps.length) {
      _c.win();
      return;
    }
    setState(() {
      _index++;
      _picked = null;
    });
  }

  void _answer(CheckStep step, String option) {
    if (_picked != null || !_c.isPlaying) return;
    setState(() => _picked = option);
    if (option == step.target.ru) {
      _c.registerCorrect(base: 15);
      Future.delayed(const Duration(milliseconds: 550), () {
        if (mounted && _picked == option) _next();
      });
    } else {
      _c.registerWrong();
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_index];
    return ListenableBuilder(
      listenable: _c,
      builder:
          (context, _) => Column(
            children: [
              _ProgressDots(count: _steps.length, current: _index),
              const SizedBox(height: 10),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder:
                      (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(.15, 0), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                  child: KeyedSubtree(
                    key: ValueKey(_index),
                    child: switch (step) {
                      CardStep(:final card) when card.isNote => _NoteView(card: card),
                      CardStep(:final card) => _WordView(card: card, controller: _c),
                      CheckStep s => _CheckView(step: s, picked: _picked, onPick: (o) => _answer(s, o)),
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (step is! CheckStep || (_picked != null && _picked != step.target.ru))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: JuicyButton(
                    label: switch (step) {
                      CardStep(:final card) when card.isNote => tr('Понятно', 'Got it'),
                      _ when _index + 1 >= _steps.length => tr('Готово', 'Done'),
                      _ => tr('Дальше', 'Next'),
                    },
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    onTap: _c.isPlaying ? _next : null,
                  ),
                )
              else
                const SizedBox(height: 60),
              const SizedBox(height: 16),
            ],
          ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: (current + 1) / count),
                duration: const Duration(milliseconds: 300),
                builder:
                    (context, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      color: AppColors.mint,
                      backgroundColor: pal.glassStrong,
                    ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Glass(
            strong: true,
            radius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Text('${current + 1}/$count', style: TextStyle(fontWeight: FontWeight.w900, color: pal.text)),
          ),
        ],
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, this.color = AppColors.cream});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.gold, width: 3),
          boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: child,
      ),
    );
  }
}

class _WordView extends StatelessWidget {
  const _WordView({required this.card, required this.controller});

  final StudyCard card;
  final MiniGameController controller;

  @override
  Widget build(BuildContext context) {
    return SpeakOnShow(
      text: card.hy,
      listenable: controller,
      ready: () => controller.isPlaying,
      delay: const Duration(milliseconds: 300),
      child: Center(
        child: SingleChildScrollView(
          child: _CardShell(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (card.emoji != null)
                  WordIcon(
                    card.emoji!,
                    size: 96,
                  ).animate().scaleXY(begin: .4, end: 1, duration: 380.ms, curve: Curves.easeOutBack),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    card.hy,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: card.hy.length > 14 ? 32 : 46,
                      fontWeight: FontWeight.w900,
                      color: AppColors.plum,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        card.tr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 19, fontStyle: FontStyle.italic, color: AppColors.dusk),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SpeakButton(card.hy),
                  ],
                ),
                const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(color: AppColors.tuff)),
                Text(
                  card.ru,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.pomegranate),
                ).animate().fadeIn(delay: 250.ms, duration: 300.ms),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteView extends StatelessWidget {
  const _NoteView({required this.card});

  final StudyCard card;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: _CardShell(
          color: const Color(0xFFFFF1CF),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const ArtIcon('ico_bulb', size: 38, fallback: '💡'),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      card.title ?? tr('Правило', 'Rule'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.plum),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(card.text, style: const TextStyle(fontSize: 18, height: 1.4, color: AppColors.plum)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckView extends StatelessWidget {
  const _CheckView({required this.step, required this.picked, required this.onPick});

  final CheckStep step;
  final String? picked;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Glass(
            strong: true,
            radius: 22,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Column(
              children: [
                Text(tr('Проверка!', 'Quick check!'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: pal.accentWarm)),
                const SizedBox(height: 2),
                Text(
                  step.prompt,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: pal.text),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SpeakButton(step.target.hy),
          const SizedBox(height: 14),
          for (final o in step.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _Option(
                text: o,
                state:
                    picked == null
                        ? null
                        : o == step.target.ru
                        ? true
                        : o == picked
                        ? false
                        : null,
                onTap: () => onPick(o),
              ),
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.text, required this.state, required this.onTap});

  final String text;

  /// true = right answer, false = wrong pick, null = neutral.
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      true => (AppColors.mintDeep, Colors.white),
      false => (AppColors.danger, Colors.white),
      null => (AppColors.cream, AppColors.ink),
    };
    final pal = context.pal;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color:
                state != null || pal.isDark
                    ? Colors.white.withValues(alpha: .75)
                    : AppColors.goldDeep.withValues(alpha: .5),
            width: 2,
          ),
          boxShadow: [BoxShadow(color: pal.shadow, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg),
        ),
      ),
    );
  }
}
