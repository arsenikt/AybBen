import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/routes.dart';
import '../../course/course.dart';
import '../meta/player_state.dart';
import 'deck_editor.dart';
import 'deck_screen.dart';
import 'srs.dart';
import 'vocab_state.dart';
import 'vocab_widgets.dart';

/// "Словарь": daily review, topic dictionaries, the player's own ones, search.
class VocabHubScreen extends ConsumerStatefulWidget {
  const VocabHubScreen({super.key});

  @override
  ConsumerState<VocabHubScreen> createState() => _VocabHubScreenState();
}

class _VocabHubScreenState extends ConsumerState<VocabHubScreen> {
  final _query = TextEditingController();
  int _tab = 0;
  bool _imported = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Words already passed in course lessons join the spaced review.
  void _importFromCourse(Course course) {
    if (_imported) return;
    _imported = true;
    final learned = ref.read(playerProvider).learnedItems(course);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(vocabProvider.notifier).importLearned(learned);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(vocabLibraryProvider);
    final s = ref.watch(vocabProvider);
    final player = ref.watch(playerProvider);
    if (lib == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    _importFromCourse(lib.course);
    final now = DateTime.now();
    final smart = lib.smartDecks(now);
    final due = smart.first;
    final q = _query.text.trim();

    // "Learn new words" goes to the current course topic, or the first topic with unseen words.
    final current = player.currentUnitIn(lib.course);
    final newDeck =
        lib.topicDecks.where((d) => d.unit == current && DeckStats(d, s, now).fresh > 0).firstOrNull ??
        lib.topicDecks.where((d) => DeckStats(d, s, now).fresh > 0).firstOrNull;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ScreenBackdrop(dim: .7),
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Словарь',
                            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, shadows: kTextShadow),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Настройки заучивания',
                          onPressed: () => _showSettings(context),
                          icon: const Icon(Icons.tune_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _Summary(lib: lib, state: s, now: now).animate().fadeIn().slideY(begin: .06, end: 0),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child:
                        due.items.isNotEmpty
                            ? JuicyButton(
                              label: 'ПОВТОРИТЬ · ${due.items.length}',
                              icon: Icons.replay_rounded,
                              expand: true,
                              height: 60,
                              fontSize: 22,
                              onTap: () => startStudy(context, ref, due),
                            ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.02, duration: 900.ms)
                            : Column(
                              children: [
                                JuicyButton(
                                  label: newDeck == null ? 'ВСЁ ВЫУЧЕНО!' : 'УЧИТЬ НОВЫЕ СЛОВА',
                                  icon: Icons.school_rounded,
                                  expand: true,
                                  height: 60,
                                  fontSize: 20,
                                  onTap: newDeck == null ? null : () => startStudy(context, ref, newDeck),
                                ),
                                if (newDeck != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Тема «${newDeck.title}»',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white70,
                                        shadows: kTextShadow,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: TextField(
                      controller: _query,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon:
                            q.isEmpty
                                ? null
                                : IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () => setState(_query.clear),
                                ),
                        hintText: 'Поиск: բարև, barev или привет',
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: .35),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                if (q.isNotEmpty)
                  ..._searchResults(lib.search(q))
                else ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text('Темы'), icon: Icon(Icons.category_rounded)),
                          ButtonSegment(value: 1, label: Text('Мои словари'), icon: Icon(Icons.bookmarks_rounded)),
                        ],
                        selected: {_tab},
                        onSelectionChanged: (v) => setState(() => _tab = v.first),
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: AppColors.gold,
                          selectedForegroundColor: AppColors.plum,
                          textStyle: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ),
                  if (_tab == 0) ..._topics(lib, s, now) else ..._mine(lib, smart, s, now),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _searchResults(List<VocabItem> found) => [
    if (found.isEmpty)
      const SliverToBoxAdapter(
        child: Padding(padding: EdgeInsets.all(32), child: Text('Ничего не нашлось', textAlign: TextAlign.center)),
      )
    else
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverWordGrid(items: found.take(80).toList(), onTap: (w) => showWordSheet(context, w)),
      ),
  ];

  List<Widget> _topics(VocabLibrary lib, VocabState s, DateTime now) {
    final out = <Widget>[];
    for (final section in lib.course.sections) {
      final decks = lib.topicDecks.where((d) => d.unit!.section == section).toList();
      if (decks.isEmpty) continue;
      out.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
            child: IconLabel(
              section.icon,
              section.title,
              size: 30,
              fallback: section.emoji,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: AppColors.gold,
                shadows: kTextShadow,
              ),
            ),
          ),
        ),
      );
      out.add(
        SliverList.builder(
          itemCount: decks.length,
          itemBuilder: (context, i) => _DeckTile(deck: decks[i], stats: DeckStats(decks[i], s, now)),
        ),
      );
    }
    return out;
  }

  List<Widget> _mine(VocabLibrary lib, List<Deck> smart, VocabState s, DateTime now) => [
    SliverList.list(
      children: [
        for (final d in smart.skip(1)) _DeckTile(deck: d, stats: DeckStats(d, s, now)),
        if (lib.userDecks.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Text(
              'Мои словари',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.gold),
            ),
          ),
        for (final d in lib.userDecks) _DeckTile(deck: d, stats: DeckStats(d, s, now)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () async {
              final id = await showDeckEditor(context, ref);
              if (id != null && mounted) {
                await Navigator.of(context).push(fadeRoute(AddWordsScreen(deckId: id)));
              }
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.gold,
              side: const BorderSide(color: AppColors.gold, width: 2),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Создать свой словарь', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
        ),
      ],
    ),
  ];

  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.plum,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _SettingsSheet(),
    );
  }
}

/// Today's numbers and how the studied words split by strength.
class _Summary extends StatelessWidget {
  const _Summary({required this.lib, required this.state, required this.now});

  final VocabLibrary lib;
  final VocabState state;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final counts = {for (final st in Strength.values) st: 0};
    for (final p in state.cards.values) {
      counts[p.strength] = counts[p.strength]! + 1;
    }
    final studied = state.cards.length;
    final learned = counts[Strength.learned]! + counts[Strength.mastered]!;
    final due = state.cards.values.where((p) => p.isDue(now)).length;
    return GamePanel(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        children: [
          Row(
            children: [
              _Num(icon: 'ico_review', value: '$due', label: 'к повторению'),
              _Num(icon: 'ico_bulb', value: '${state.newTodayAt(now)}/${state.dailyNew}', label: 'новых сегодня'),
              _Num(icon: 'ico_crown', value: '$learned', label: 'выучено'),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child:
                  studied == 0
                      ? const ColoredBox(color: Colors.white12)
                      : Row(
                        children: [
                          for (final st in Strength.values.skip(1))
                            if (counts[st]! > 0)
                              Expanded(flex: counts[st]!, child: ColoredBox(color: strengthColor(st))),
                        ],
                      ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 2,
            alignment: WrapAlignment.center,
            children: [
              for (final st in Strength.values.skip(1))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: strengthColor(st), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${st.label} ${counts[st]}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
            ],
          ),
          if (studied == 0)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Выбери тему и начни учить — слова вернутся на повторение именно тогда, когда начнут забываться.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white70),
              ),
            ),
        ],
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num({required this.icon, required this.value, required this.label});

  final String icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          ArtIcon(icon, size: 38),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.gold),
            ),
          ),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ],
      ),
    );
  }
}

class _DeckTile extends StatelessWidget {
  const _DeckTile({required this.deck, required this.stats});

  final Deck deck;
  final DeckStats stats;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: Colors.black.withValues(alpha: .38),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(fadeRoute(DeckScreen(deckId: deck.id))),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: stats.due > 0 ? AppColors.apricot.withValues(alpha: .7) : Colors.white12,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                ProgressRing(value: stats.mastery, size: 66, stroke: 4, child: DeckBadge(deck: deck, size: 46)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deck.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        stats.total == 0
                            ? deck.subtitle
                            : '${stats.total} ${plural(stats.total, 'слово', 'слова', 'слов')} · выучено ${stats.learned}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.tuffLight),
                      ),
                    ],
                  ),
                ),
                if (stats.due > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.apricot, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      '${stats.due}',
                      style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.plum),
                    ),
                  )
                else if (stats.total > 0 && stats.learned == stats.total)
                  const ArtIcon('ico_check', size: 28, fallback: '✅')
                else
                  const Icon(Icons.chevron_right_rounded, color: Colors.white54),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Study settings and a short "how it works".
class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(vocabProvider);
    final n = ref.read(vocabProvider.notifier);
    Widget chips(List<int> values, int selected, ValueChanged<int> onPick) => Wrap(
      spacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text('$v'),
            selected: v == selected,
            onSelected: (_) => onPick(v),
            selectedColor: AppColors.gold,
            labelStyle: TextStyle(fontWeight: FontWeight.w900, color: v == selected ? AppColors.plum : AppColors.cream),
          ),
      ],
    );
    const h = TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.gold);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .75,
      maxChildSize: .92,
      builder:
          (context, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            children: [
              const Text('Заучивание', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              const Text('Новых слов в день', style: h),
              const SizedBox(height: 6),
              chips(const [5, 10, 15, 20, 30], s.dailyNew, n.setDailyNew),
              const SizedBox(height: 4),
              const Text(
                '10 в день — это ~300 слов в месяц без перегруза. Больше новых сегодня = больше повторений завтра.',
                style: TextStyle(fontSize: 13, color: Colors.white70),
              ),
              const SizedBox(height: 16),
              const Text('Карточек за сессию', style: h),
              const SizedBox(height: 6),
              chips(const [10, 15, 20, 30], s.sessionSize, n.setSessionSize),
              const SizedBox(height: 16),
              const Text('Направление карточек', style: h),
              for (final d in CardDirection.values)
                RadioListTile<CardDirection>(
                  value: d,
                  groupValue: s.direction,
                  onChanged: (v) => n.setDirection(v!),
                  title: Text(d.label),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              const SizedBox(height: 10),
              const Text('Как это работает', style: h),
              const SizedBox(height: 6),
              for (final (icon, title, text) in const [
                (
                  'ico_timer',
                  'Интервальные повторения',
                  'Слово возвращается прямо перед тем, как забудется: через 10 минут, день, 3 дня, неделю, месяц…',
                ),
                (
                  'ico_bulb',
                  'Активное вспоминание',
                  'Сначала вспомни сам, потом смотри ответ. Честная оценка «Не помню / Трудно / Помню / Легко» задаёт следующий интервал.',
                ),
                (
                  'ico_k_learn',
                  'Картинка + слово',
                  'Крупная картинка рядом со словом запоминается вдвое лучше, чем голый перевод.',
                ),
                (
                  'ico_k_build',
                  'От узнавания к письму',
                  'Новое слово сначала узнаёшь среди вариантов, потом вспоминаешь по-армянски, потом собираешь по буквам.',
                ),
                (
                  'ico_k_mixed',
                  'Малые порции и перемешивание',
                  'Новые слова идут по три, вперемешку с повторением. Ошибка вернёт слово через пару карточек.',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArtIcon(icon, size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                            Text(text, style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.3)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder:
                        (context) => AlertDialog(
                          backgroundColor: AppColors.plum,
                          title: const Text('Сбросить прогресс словаря?'),
                          content: const Text('История повторений обнулится. Твои словари и избранное останутся.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
                            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Сбросить')),
                          ],
                        ),
                  );
                  if (ok == true) n.resetProgress();
                },
                icon: const Icon(Icons.restart_alt_rounded, color: AppColors.danger),
                label: const Text('Сбросить прогресс словаря', style: TextStyle(color: AppColors.danger)),
              ),
            ],
          ),
    );
  }
}
