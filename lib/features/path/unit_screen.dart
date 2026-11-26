import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/assets/app_assets.dart';
import '../../core/assets/asset_registry.dart';
import '../../core/audio/voice.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/routes.dart';
import '../../core/widgets/speak_button.dart';
import '../../course/course.dart';
import '../../course/lesson_generator.dart';
import '../../data/armenian_alphabet.dart';
import '../feed/feed_screen.dart';
import '../meta/player_state.dart';
import '../vocab/deck_screen.dart';
import '../vocab/srs.dart';
import '../vocab/vocab_state.dart';
import '../vocab/vocab_widgets.dart';
import '../../core/l10n/l10n.dart';

/// One topic: its lesson path, dictionary and cheat sheet, all on the topic's own scene.
class UnitScreen extends ConsumerWidget {
  const UnitScreen({super.key, required this.unitId});

  final String unitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider).valueOrNull;
    final unit = course?.unit(unitId);
    if (course == null || unit == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final player = ref.watch(playerProvider);
    final next = player.nextLesson(unit);

    void play([int? start]) {
      ref.read(playerProvider.notifier).selectUnit(unit.id);
      Navigator.of(context).push(fadeRoute(FeedScreen(unitId: unit.id, startLesson: start)));
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            ScreenBackdrop(asset: AppAssets.background(unit.background), dim: .74, soft: true),
            NestedScrollView(
              headerSliverBuilder:
                  (context, _) => [
                    SliverToBoxAdapter(child: _Hero(unit: unit, player: player, next: next, onPlay: play)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                        child: Glass(
                          strong: true,
                          radius: 18,
                          padding: EdgeInsets.zero,
                          child: TabBar(
                            indicatorSize: TabBarIndicatorSize.label,
                            indicatorWeight: 3,
                            dividerColor: Colors.transparent,
                            tabs: [Tab(text: tr('Уроки', 'Lessons')), Tab(text: tr('Словарь', 'Words')), Tab(text: tr('Шпаргалка', 'Cheat sheet'))],
                          ),
                        ),
                      ),
                    ),
                  ],
              body: TabBarView(
                children: [
                  _LessonPath(unit: unit, player: player, onPlay: play),
                  _Dictionary(unit: unit),
                  _CheatSheet(unit: unit),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.unit, required this.player, required this.next, required this.onPlay});

  final CourseUnit unit;
  final PlayerState player;
  final Lesson? next;
  final void Function([int? start]) onPlay;

  @override
  Widget build(BuildContext context) {
    final done = player.unitDone(unit);
    final total = unit.lessons.length;
    final pad = MediaQuery.paddingOf(context);
    final pal = context.pal;
    // The topic's own scene, sharp here, under a wash that deepens towards the text.
    final bg = AssetRegistry.instance.resolve(AppAssets.background(unit.background));
    final textStyle = TextStyle(color: pal.text, shadows: pal.textShadow);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: bg == null ? AppGradients.byName(unit.palette) : null,
        image:
            bg == null
                ? null
                : DecorationImage(image: AssetImage(bg), fit: BoxFit.cover, alignment: const Alignment(0, -.4)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [BoxShadow(color: pal.shadow, blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              pal.scrim.withValues(alpha: pal.isDark ? .2 : .3),
              pal.scrim.withValues(alpha: pal.isDark ? .58 : .7),
              pal.scrim.withValues(alpha: pal.isDark ? .86 : .9),
            ],
            stops: const [0, .42, 1],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Spacer(),
                  Glass(
                    radius: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: IconLabel(
                      unit.section.icon,
                      unit.section.title,
                      size: 20,
                      fallback: unit.section.emoji,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: pal.text),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  UnitBadge(unit: unit, size: 76)
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -4, duration: 1400.ms, curve: Curves.easeInOut),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(unit.title, style: textStyle.copyWith(fontSize: 28, fontWeight: FontWeight.w900)),
                        if (unit.subtitle.isNotEmpty)
                          Text(unit.subtitle, style: textStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : done / total,
                        minHeight: 12,
                        color: AppColors.gold,
                        backgroundColor: pal.track,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('$done/$total  ·  ', style: textStyle.copyWith(fontWeight: FontWeight.w900)),
                  IconLabel(
                    'ico_star',
                    '${player.unitStars(unit)}',
                    size: 22,
                    gap: 3,
                    style: textStyle.copyWith(fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              JuicyButton(
                label:
                    next == null
                        ? tr('ПОВТОРЯТЬ', 'REVIEW')
                        : done == 0
                        ? tr('НАЧАТЬ ТЕМУ', 'START TOPIC')
                        : tr('ПРОДОЛЖИТЬ', 'CONTINUE'),
                icon: next == null ? Icons.replay_rounded : Icons.play_arrow_rounded,
                expand: true,
                height: 56,
                onTap: () => onPlay(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Lessons ----------------------------------------------------------------

class _LessonPath extends StatelessWidget {
  const _LessonPath({required this.unit, required this.player, required this.onPlay});

  final CourseUnit unit;
  final PlayerState player;
  final void Function([int? start]) onPlay;

  @override
  Widget build(BuildContext context) {
    final lessons = unit.lessons;
    final next = player.nextLesson(unit);
    return LayoutBuilder(
      builder: (context, box) {
        final amp = math.min(box.maxWidth * .26, 110.0);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 40),
          itemCount: lessons.length + 1,
          itemBuilder: (context, i) {
            final x = math.sin(i * .9) * amp;
            if (i == lessons.length) {
              return _ReviewNode(offset: x, open: next == null, onTap: () => onPlay(lessons.length));
            }
            final l = lessons[i];
            final state =
                player.isDone(l.id)
                    ? _NodeState.done
                    : identical(l, next)
                    ? _NodeState.current
                    : _NodeState.locked;
            return _LessonNode(
              lesson: l,
              offset: x,
              state: state,
              stars: player.lessonStars[l.id] ?? 0,
              onTap:
                  state == _NodeState.locked
                      ? () => ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(tr('Сначала пройди предыдущий урок', 'Finish the previous lesson first'))))
                      : () => onPlay(i),
            ).animate().fadeIn(delay: (30 * i).ms).scaleXY(begin: .8, end: 1, delay: (30 * i).ms);
          },
        );
      },
    );
  }
}

enum _NodeState { done, current, locked }

class _LessonNode extends StatelessWidget {
  const _LessonNode({
    required this.lesson,
    required this.offset,
    required this.state,
    required this.stars,
    required this.onTap,
  });

  final Lesson lesson;
  final double offset;
  final _NodeState state;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final (medal, grad) = switch (state) {
      _NodeState.done => ('node_done', AppGradients.gold),
      _NodeState.current => ('node_current', const LinearGradient(colors: [Color(0xFFFFB36B), AppColors.pomegranate])),
      _NodeState.locked => ('node_locked', LinearGradient(colors: [Colors.grey.shade700, Colors.grey.shade800])),
    };
    final locked = state == _NodeState.locked;
    Widget node = GestureDetector(
      onTap: onTap,
      child: Medallion(
        medal: medal,
        fallback: grad,
        size: 84,
        glow: state == _NodeState.current ? AppColors.apricot : null,
        child: Opacity(
          opacity: locked ? .55 : 1,
          child: ArtIcon(
            locked ? 'ico_lock' : lesson.kind.icon,
            size: locked ? 34 : 46,
            fallback: locked ? '🔒' : lesson.kind.emoji,
          ),
        ),
      ),
    );
    if (state == _NodeState.current) {
      node = node.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.07, duration: 800.ms);
    }
    return Transform.translate(
      offset: Offset(offset, 0),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          children: [
            if (state == _NodeState.current)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.pomegranate.withValues(alpha: .5)),
                ),
                child: Text(tr('СТАРТ', 'START'), style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.pomegranate)),
              ),
            node,
            const SizedBox(height: 4),
            // Title (and stars) on a small glass plate: readable over any part of the scene.
            Glass(
              strong: !locked,
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (state == _NodeState.done)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var s = 0; s < 3; s++)
                            Opacity(
                              opacity: s < stars ? 1 : .3,
                              child: const ArtIcon('ico_star', size: 16, fallback: '⭐'),
                            ),
                        ],
                      ),
                    Text(
                      lesson.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: locked ? pal.textFaint : pal.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewNode extends StatelessWidget {
  const _ReviewNode({required this.offset, required this.open, required this.onTap});

  final double offset;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Transform.translate(
      offset: Offset(offset, 0),
      child: Column(
        children: [
          Opacity(
            opacity: open ? 1 : .5,
            child: GestureDetector(
              onTap: open ? onTap : null,
              child: Medallion(
                medal: 'node_review',
                fallback: AppGradients.mint,
                size: 100,
                child: ArtIcon(open ? 'ico_review' : 'ico_lock', size: 52, fallback: open ? '🔁' : '🔒'),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Glass(
            strong: true,
            radius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Text(
              open ? tr('Бесконечное повторение', 'Endless review') : tr('Повторение — после всех уроков', 'Review unlocks after all lessons'),
              style: TextStyle(fontWeight: FontWeight.w800, color: open ? pal.text : pal.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Dictionary ---------------------------------------------------------------

class _Dictionary extends StatelessWidget {
  const _Dictionary({required this.unit});

  final CourseUnit unit;

  @override
  Widget build(BuildContext context) {
    final letters = unit.letters.map(letterByUpper).whereType<ArmLetter>().toList();
    void open(VocabItem w) => showWordSheet(context, w);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverList.list(
            children: [
              if (unit.words.isNotEmpty || unit.phrases.isNotEmpty) ...[
                _StudyWordsCard(unit: unit),
                const SizedBox(height: 16),
              ],
              if (letters.isNotEmpty) ...[
                _Heading(tr('Буквы', 'Letters')),
                Wrap(spacing: 10, runSpacing: 10, children: [for (final l in letters) _LetterChip(letter: l)]),
                const SizedBox(height: 18),
              ],
              if (unit.words.isNotEmpty) _Heading(letters.isEmpty ? tr('Слова', 'Words') : tr('Слова для чтения', 'Reading words')),
            ],
          ),
        ),
        if (unit.words.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverWordGrid(items: unit.words, onTap: open),
          ),
        if (unit.phrases.isNotEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
            sliver: SliverToBoxAdapter(child: _Heading(tr('Фразы', 'Phrases'))),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.list(children: [for (final p in unit.phrases) _WordRow(item: p, onTap: () => open(p))]),
          ),
        ],
        if (unit.sentences.isNotEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
            sliver: SliverToBoxAdapter(child: _Heading(tr('Примеры', 'Examples'))),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.list(
              children: [
                for (final s in unit.sentences)
                  _WordRow(item: VocabItem.fromJson({...s, 'tr': s['tr'] ?? ''}), showMark: false),
              ],
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );
  }
}

/// "Learn these words" — the topic as a spaced-repetition deck.
class _StudyWordsCard extends ConsumerWidget {
  const _StudyWordsCard({required this.unit});

  final CourseUnit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deck = ref.watch(vocabLibraryProvider)?.deck(topicDeckId(unit), DateTime.now());
    if (deck == null) return const SizedBox.shrink();
    final stats = DeckStats(deck, ref.watch(vocabProvider), DateTime.now());
    return GestureDetector(
      onTap: () => Navigator.of(context).push(fadeRoute(DeckScreen(deckId: deck.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2E7D55), Color(0xFF1F5A3E)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.mint, width: 2),
          boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            ProgressRing(
              value: stats.mastery,
              size: 60,
              color: AppColors.gold,
              child: const ArtIcon('ico_k_learn', size: 38, fallback: '🃏'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Учить слова темы', 'Study topic words'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  Text(
                    stats.due > 0
                        ? tr('К повторению: ${stats.due} · выучено ${stats.learned}/${stats.total}', 'To review: ${stats.due} · learned ${stats.learned}/${stats.total}')
                        : tr('Карточки, тесты, сборка слов · выучено ${stats.learned}/${stats.total}', 'Cards, quizzes, spelling · learned ${stats.learned}/${stats.total}'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFE3F5EA)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 30, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: pal.accent, shadows: pal.textShadow),
      ),
    );
  }
}

class _LetterChip extends StatelessWidget {
  const _LetterChip({required this.letter});

  final ArmLetter letter;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => VoiceService.instance.speak(letter.lower),
      child: Container(
        width: 74,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold, width: 2),
          boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: Column(
          children: [
            Text(
              '${letter.upper}${letter.lower}',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.ink),
            ),
            Text(letter.name, style: const TextStyle(fontSize: 12, color: AppColors.dusk, fontWeight: FontWeight.w700)),
            Text(
              letter.sound,
              style: const TextStyle(fontSize: 12, color: AppColors.pomegranate, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _WordRow extends ConsumerWidget {
  const _WordRow({required this.item, this.showMark = true, this.onTap});

  final VocabItem item;
  final bool showMark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = showMark ? ref.watch(vocabProvider.select((s) => s.cards[item.hy])) : null;
    final pal = context.pal;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: pal.glassStrong,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p != null ? strengthColor(p.strength).withValues(alpha: .7) : pal.outline),
        ),
        child: Row(
          children: [
            if (item.emoji != null) ...[WordIcon(item.emoji!, size: 56), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.hy, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: pal.text)),
                  if (item.tr.isNotEmpty)
                    Text(item.tr, style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: pal.textMuted)),
                  Text(item.ru, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.accentWarm)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SpeakButton(item.hy, size: 36),
            if (showMark) ...[
              const SizedBox(width: 8),
              StrengthMeter(strength: p?.strength ?? Strength.fresh, track: pal.track),
            ],
          ],
        ),
      ),
    );
  }
}

// --- Cheat sheet ----------------------------------------------------------------

class _CheatSheet extends StatelessWidget {
  const _CheatSheet({required this.unit});

  final CourseUnit unit;

  @override
  Widget build(BuildContext context) {
    if (unit.notes.isEmpty) {
      return Center(
        child: Glass(
          strong: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(tr('Для этой темы шпаргалки нет', 'No cheat sheet for this topic'), style: TextStyle(color: context.pal.text)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      itemCount: unit.notes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder:
          (context, i) => Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1CF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.goldDeep.withValues(alpha: .35)),
              boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ArtIcon('ico_bulb', size: 30, fallback: '💡'),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(unit.notes[i], style: const TextStyle(fontSize: 16, height: 1.4, color: AppColors.ink)),
                ),
              ],
            ),
          ).animate().fadeIn(delay: (50 * i).ms).slideY(begin: .1, end: 0),
    );
  }
}
