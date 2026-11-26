import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/assets/app_assets.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/routes.dart';
import '../../course/course.dart';
import 'deck_editor.dart';
import 'srs.dart';
import 'study_screen.dart';
import 'study_session.dart';
import 'vocab_state.dart';
import 'vocab_widgets.dart';
import '../../core/l10n/l10n.dart';

/// Plans a session over [deck] and opens it. When there is nothing to do it
/// explains why — and past the daily limit offers five more new words.
Future<void> startStudy(
  BuildContext context,
  WidgetRef ref,
  Deck deck, {
  StudyMode mode = StudyMode.smart,
  bool practice = false,
  int? newLimit,
}) async {
  final lib = ref.read(vocabLibraryProvider);
  if (lib == null) return;
  final s = ref.read(vocabProvider);
  final now = DateTime.now();
  final session = StudySession.plan(
    items: deck.items,
    progress: s.cards,
    pool: lib.allItems,
    now: now,
    mode: mode,
    direction: s.direction,
    newLimit: newLimit ?? s.newLeft(now),
    size: s.sessionSize,
    practice: practice,
  );
  if (!session.isEmpty) {
    await Navigator.of(
      context,
    ).push(fadeRoute(StudyScreen(session: session, title: deck.title, background: deck.unit?.background)));
    return;
  }

  final stats = DeckStats(deck, s, now);
  if (!practice && stats.fresh > 0) {
    final more = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(tr('На сегодня хватит новых слов', 'Enough new words for today')),
            content: Text(
              tr('Ты уже взял ${s.dailyNew} ${plural(s.dailyNew, 'новое слово', 'новых слова', 'новых слов')} за день. '
              'Мозгу нужно время, чтобы их закрепить: лучше повторить завтра, чем забыть всё сразу.', 'You have already taken ${s.dailyNew} ${enPlural(s.dailyNew, 'new word', 'new words')} today. ' 'Your brain needs time to keep them: better to review tomorrow than to forget it all at once.'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Ладно', 'OK'))),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Ещё 5 слов', '5 more words'))),
            ],
          ),
    );
    if (more == true && context.mounted) await startStudy(context, ref, deck, mode: mode, newLimit: 5);
    return;
  }
  if (!context.mounted) return;
  final nextDue = deck.items
      .map((w) => s.cards[w.hy]?.due)
      .whereType<DateTime>()
      .fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
  final text = switch ((practice, deck.items.isEmpty, nextDue)) {
    (_, true, _) => tr('В словаре пока нет слов', 'No words in this dictionary yet'),
    (true, _, _) => tr('Сначала выучи хотя бы одно слово', 'Learn at least one word first'),
    (_, _, final DateTime d) => tr('Всё повторено! Следующий повтор через ${Srs.wait(d.difference(now))}', 'All reviewed! Next review in ${Srs.wait(d.difference(now))}'),
    _ => tr('Всё повторено!', 'All reviewed!'),
  };
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Deck picture: topic icon / letter tile, smart-deck icon, or the user's emoji.
class DeckBadge extends StatelessWidget {
  const DeckBadge({super.key, required this.deck, this.size = 56});

  final Deck deck;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (deck.unit != null) return UnitBadge(unit: deck.unit!, size: size);
    if (deck.icon != null) return ArtIcon(deck.icon!, size: size, fallback: deck.emoji);
    return SizedBox.square(
      dimension: size,
      child: Center(child: Text(deck.emoji, style: TextStyle(fontSize: size * .7))),
    );
  }
}

enum _Filter {
  all(L('Все', 'All')),
  fresh(L('Новые', 'New')),
  learning(L('Учу', 'Learning')),
  learned(L('Выучено', 'Learned'));

  const _Filter(this._label);

  final L _label;
  String get label => _label.text;

  bool test(CardProgress? p) => switch (this) {
    _Filter.all => true,
    _Filter.fresh => p == null,
    _Filter.learning => p != null && p.strength.index < Strength.learned.index,
    _Filter.learned => p != null && p.strength.index >= Strength.learned.index,
  };
}

/// One dictionary: its words as big picture cards, how well they are known,
/// the study mode and the "learn" / "drill" buttons.
class DeckScreen extends ConsumerStatefulWidget {
  const DeckScreen({super.key, required this.deckId});

  final String deckId;

  @override
  ConsumerState<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends ConsumerState<DeckScreen> {
  StudyMode _mode = StudyMode.smart;
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(vocabLibraryProvider);
    final s = ref.watch(vocabProvider);
    final now = DateTime.now();
    final deck = lib?.deck(widget.deckId, now);
    if (lib == null || deck == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final stats = DeckStats(deck, s, now);
    final todo = stats.due + (stats.fresh > 0 ? s.newLeft(now).clamp(0, stats.fresh) : 0);
    final shown = deck.items.where((w) => _filter.test(s.cards[w.hy])).toList();
    final pal = context.pal;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // A topic's dictionary lives on that topic's scene.
          ScreenBackdrop(
            asset: deck.unit == null ? AppAssets.bgPath : AppAssets.background(deck.unit!.background),
            dim: .74,
            soft: true,
          ),
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header(context, deck, stats)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ModePicker(mode: _mode, onChanged: (m) => setState(() => _mode = m)),
                        const SizedBox(height: 12),
                        JuicyButton(
                          label: switch ((stats.due, todo)) {
                            (> 0, _) =>
                              tr('ПОВТОРИТЬ · ${stats.due}${todo > stats.due ? ' + ${todo - stats.due} новых' : ''}', 'REVIEW · ${stats.due}${todo > stats.due ? ' + ${todo - stats.due} new' : ''}'),
                            (_, > 0) => tr('УЧИТЬ · $todo ${plural(todo, 'новое', 'новых', 'новых')}', 'LEARN · $todo new'),
                            _ => tr('УЧИТЬ', 'LEARN'),
                          },
                          icon: Icons.school_rounded,
                          expand: true,
                          height: 58,
                          onTap: deck.items.isEmpty ? null : () => startStudy(context, ref, deck, mode: _mode),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _SmallAction(
                                icon: Icons.fitness_center_rounded,
                                label: tr('Тренировать', 'Practise'),
                                onTap:
                                    stats.started == 0
                                        ? null
                                        : () => startStudy(context, ref, deck, mode: _mode, practice: true),
                              ),
                            ),
                            if (deck.editable) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: _SmallAction(
                                  icon: Icons.add_rounded,
                                  label: tr('Добавить слова', 'Add words'),
                                  onTap: () => Navigator.of(context).push(fadeRoute(AddWordsScreen(deckId: deck.id))),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final f in _Filter.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text('${f.label} ${deck.items.where((w) => f.test(s.cards[w.hy])).length}'),
                                    selected: _filter == f,
                                    onSelected: (_) => setState(() => _filter = f),
                                    selectedColor: AppColors.gold,
                                    labelStyle: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: _filter == f ? AppColors.ink : pal.text,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                if (deck.items.isEmpty)
                  SliverToBoxAdapter(child: _Empty(deck: deck))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                    sliver: SliverWordGrid(
                      items: shown,
                      onTap: (w) => showWordSheet(context, w, userDeckId: deck.editable ? deck.id : null),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, Deck deck, DeckStats stats) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        children: [
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const Spacer(),
              if (deck.editable)
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert_rounded, color: pal.text),
                  onSelected: (v) async {
                    if (v == 'edit') {
                      await showDeckEditor(context, ref, deck: ref.read(vocabProvider).deck(deck.id));
                    } else if (v == 'delete' && await _confirmDelete(context, deck)) {
                      ref.read(vocabProvider.notifier).deleteDeck(deck.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  itemBuilder:
                      (_) => [
                        PopupMenuItem(value: 'edit', child: Text(tr('Переименовать', 'Rename'))),
                        PopupMenuItem(value: 'delete', child: Text(tr('Удалить словарь', 'Delete dictionary'))),
                      ],
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                DeckBadge(deck: deck, size: 84)
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .moveY(begin: 0, end: -4, duration: 1400.ms, curve: Curves.easeInOut),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deck.title,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: pal.text,
                          shadows: pal.textShadow,
                        ),
                      ),
                      if (deck.subtitle.isNotEmpty)
                        Text(
                          deck.subtitle,
                          style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700, shadows: pal.textShadow),
                        ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: stats.mastery,
                          minHeight: 10,
                          color: AppColors.mint,
                          backgroundColor: pal.track,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr('Выучено ${stats.learned}/${stats.total} · к повтору ${stats.due} · новых ${stats.fresh}', 'Learned ${stats.learned}/${stats.total} · due ${stats.due} · new ${stats.fresh}'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: pal.textMuted,
                          shadows: pal.textShadow,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context, Deck deck) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: Text(tr('Удалить «${deck.title}»?', 'Delete “${deck.title}”?')),
              content: Text(tr('Слова останутся в повторении, пропадёт только сам словарь.', 'The words stay in your reviews, only the dictionary is removed.')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Отмена', 'Cancel'))),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(tr('Удалить', 'Delete')),
                ),
              ],
            ),
      ) ??
      false;
}

class _ModePicker extends StatelessWidget {
  const _ModePicker({required this.mode, required this.onChanged});

  final StudyMode mode;
  final ValueChanged<StudyMode> onChanged;

  static IconData icon(StudyMode m) => switch (m) {
    StudyMode.smart => Icons.auto_awesome_rounded,
    StudyMode.cards => Icons.style_rounded,
    StudyMode.quiz => Icons.quiz_rounded,
    StudyMode.build => Icons.extension_rounded,
    StudyMode.listen => Icons.headphones_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: pal.glassStrong,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.outline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (final m in StudyMode.values)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(m),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: m == mode ? AppColors.gold : pal.surfaceMuted,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Icon(icon(m), color: m == mode ? AppColors.ink : pal.text),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              m.label,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: m == mode ? AppColors.ink : pal.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            mode.hint,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: pal.textMuted),
          ),
        ],
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: pal.text,
        backgroundColor: pal.glass,
        side: BorderSide(color: pal.outlineStrong, width: 1.5),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: Icon(icon),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.deck});

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final text = switch (deck.id) {
      VocabLibrary.dueId => tr('Сейчас нечего повторять — отличная работа!', 'Nothing to review right now. Great job!'),
      VocabLibrary.favId => tr('Отмечай слова звёздочкой, и они соберутся здесь', 'Star words and they will gather here'),
      VocabLibrary.hardId => tr('Трудных слов нет. Слова, которые часто забываются, появятся здесь', 'No hard words. Words you often forget will show up here'),
      VocabLibrary.allId => tr('Начни учить любую тему — слова появятся здесь', 'Start any topic and the words will appear here'),
      _ => tr('Пусто. Добавь слова из тем курса или свои собственные', 'Empty. Add words from course topics or your own'),
    };
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Glass(
        strong: true,
        radius: 22,
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const ArtIcon('ico_books', size: 90, fallback: '📚'),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.pal.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unit dictionary → the same words as a study deck.
String topicDeckId(CourseUnit u) => 'u:${u.id}';
