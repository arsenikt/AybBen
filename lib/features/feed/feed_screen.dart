import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/game_image.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/shimmer.dart';
import '../../course/course.dart';
import '../../course/lesson_generator.dart';
import '../../engine/mini_game_host.dart';
import '../../engine/mini_game_level.dart';
import '../meta/player_state.dart';

/// The vertical "Reels" feed of one topic: its lessons in order, then
/// endless review pages built from the same material.
///
/// Scrolling is locked while the current page isn't completed; winning a page
/// unlocks it and auto-advances to the next one.
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key, this.unitId, this.startLesson});

  /// Topic to play; null = the player's current topic.
  final String? unitId;

  /// Lesson index to open at; null = the first unfinished one.
  final int? startLesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.plumDeep,
      body: ref
          .watch(courseProvider)
          .when(
            loading: () => const _FeedSkeleton(),
            error:
                (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Ошибка курса:\n$e'))),
            data: (course) {
              final player = ref.read(playerProvider);
              final unit = course.unit(unitId ?? '') ?? player.currentUnitIn(course);
              final start = startLesson ?? player.nextLesson(unit)?.index ?? unit.lessons.length;
              return _UnitFeed(key: ValueKey(unit.id), course: course, unit: unit, start: start);
            },
          ),
    );
  }
}

class _UnitFeed extends ConsumerStatefulWidget {
  const _UnitFeed({super.key, required this.course, required this.unit, required this.start});

  final Course course;
  final CourseUnit unit;
  final int start;

  @override
  ConsumerState<_UnitFeed> createState() => _UnitFeedState();
}

class _UnitFeedState extends ConsumerState<_UnitFeed> {
  late final PageController _pages = PageController(initialPage: widget.start);
  late int _current = widget.start;

  /// Review pages have no saved progress: they unlock per session.
  final Set<int> _sessionWon = {};

  /// Levels are generated once per page so rebuilds don't reshuffle them.
  final Map<int, (Lesson, MiniGameLevel)> _built = {};

  CourseUnit get _unit => widget.unit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(playerProvider.notifier).selectUnit(_unit.id);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Lesson _lessonAt(int i) => i < _unit.lessons.length ? _unit.lessons[i] : widget.course.generator.review(_unit, i);

  (Lesson, MiniGameLevel) _page(int i) => _built.putIfAbsent(i, () {
    final lesson = _lessonAt(i);
    final hints = ref.read(playerProvider).difficultyFor(lesson.id).hints;
    return (lesson, lesson.build(LessonContext(seed: i, hints: hints)));
  });

  bool _isCompleted(PlayerState p, int i) =>
      i < _unit.lessons.length ? p.isDone(_unit.lessons[i].id) : _sessionWon.contains(i);

  void _goNext(int from) {
    if (!mounted || _current != from || !_pages.hasClients) return;
    _pages.animateToPage(from + 1, duration: const Duration(milliseconds: 520), curve: Curves.easeInOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(playerProvider);
    final n = _unit.lessons.length;

    return Stack(
      children: [
        PageView.builder(
          controller: _pages,
          scrollDirection: Axis.vertical,
          // Locked until the current mini-game is passed.
          physics: _isCompleted(player, _current) ? const PageScrollPhysics() : const NeverScrollableScrollPhysics(),
          onPageChanged: (i) => setState(() => _current = i),
          itemBuilder: (context, index) {
            final (lesson, level) = _page(index);
            final review = index >= n;
            return MiniGameHost(
              key: ValueKey('page$index'),
              level: level,
              feedIndex: index,
              active: index == _current,
              completed: _isCompleted(player, index),
              difficulty: player.difficultyFor(lesson.id),
              skipLabel: review ? 'Пропустить' : 'К темам',
              onResult: (result, replay) {
                final reward = ref
                    .read(playerProvider.notifier)
                    .recordLesson(result, lesson: lesson, baseReward: level.reward, replay: replay);
                if (result.won && review) setState(() => _sessionWon.add(index));
                return reward;
              },
              onNext: () => _goNext(index),
              onSkip: () {
                if (review) {
                  setState(() => _sessionWon.add(index));
                  _goNext(index);
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            );
          },
        ),
        _TopBar(
          coins: player.coins,
          unit: _unit,
          label: _current < n ? 'Урок ${_current + 1}/$n' : '🔁 Повторение',
          done: player.unitDone(_unit),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.coins, required this.unit, required this.label, required this.done});

  final int coins;
  final CourseUnit unit;
  final String label;
  final int done;

  @override
  Widget build(BuildContext context) {
    final total = unit.lessons.length;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
        child: Row(
          children: [
            IconButton.filledTonal(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        value: total == 0 ? 0 : done / total,
                        strokeWidth: 3,
                        color: AppColors.mint,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            CoinBadge(coins: coins),
          ],
        ),
      ),
    );
  }
}

/// Loading state: a shimmering fake page.
class _FeedSkeleton extends StatelessWidget {
  const _FeedSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(h / 2)),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        const SceneBackdrop(palette: 'dusk'),
        Shimmer(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 90, 24, 24),
              child: Column(
                children: [
                  bar(160, 18),
                  const SizedBox(height: 12),
                  bar(220, 30),
                  const SizedBox(height: 40),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(28)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  bar(double.infinity, 56),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
