import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/routes.dart';
import '../../course/course.dart';
import '../../engine/difficulty.dart';
import '../meta/player_state.dart';
import '../progress/progress_screen.dart';
import 'unit_screen.dart';

/// "Путь изучения": the course map. Progress summary on top, section tabs,
/// and the topics of the selected section with their progress.
class PathScreen extends ConsumerStatefulWidget {
  const PathScreen({super.key});

  @override
  ConsumerState<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends ConsumerState<PathScreen> {
  int? _section;

  @override
  Widget build(BuildContext context) {
    final courseAsync = ref.watch(courseProvider);
    final player = ref.watch(playerProvider);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ScreenBackdrop(),
          SafeArea(
            child: courseAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Ошибка курса: $e')),
              data: (course) {
                final current = player.currentUnitIn(course);
                final sectionIndex = _section ?? course.sections.indexOf(current.section);
                final section = course.sections[sectionIndex];
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _TopBar(coins: player.coins)),
                    SliverToBoxAdapter(
                      child: _SummaryCard(course: course, player: player).animate().fadeIn().slideY(begin: .08, end: 0),
                    ),
                    SliverToBoxAdapter(
                      child: _SectionTabs(
                        course: course,
                        player: player,
                        selected: sectionIndex,
                        onSelect: (i) => setState(() => _section = i),
                      ),
                    ),
                    SliverToBoxAdapter(child: _SectionHeader(section: section, player: player)),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      sliver: SliverList.separated(
                        itemCount: section.units.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final u = section.units[i];
                          return _UnitCard(
                                key: ValueKey(u.id),
                                unit: u,
                                player: player,
                                isCurrent: u.id == current.id,
                                locked: !player.sectionUnlocked(section),
                              )
                              .animate()
                              .fadeIn(delay: (40 * i).ms, duration: 250.ms)
                              .slideX(begin: .06, end: 0, delay: (40 * i).ms);
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
      child: Row(
        children: [
          IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
          const Expanded(child: Text('Путь изучения', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900))),
          CoinBadge(coins: coins),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.course, required this.player});

  final Course course;
  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final words = player.learnedItems(course).length;
    final diff = Difficulty.forProgress(completedLessons: player.completedLessons, calm: player.calmMode);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(fadeRoute(const ProgressScreen())),
      child: GamePanel(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                ProgressRing(
                  value: player.levelProgress,
                  size: 64,
                  color: AppColors.gold,
                  stroke: 6,
                  child: Text(
                    '${player.level}',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.gold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Уровень ${player.level} · ${diff.label}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${player.xp} XP · до следующего ${PlayerState.xpForLevel(player.level + 1) - player.xp}',
                        style: const TextStyle(color: AppColors.tuffLight, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Пройдено ${player.completedLessons} из ${course.lessonCount} уроков',
                        style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white70),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Stat(icon: 'ico_flame', value: '${player.liveStreak(DateTime.now())}', label: 'дней подряд'),
                _Stat(icon: 'ico_books', value: '$words', label: 'слов и фраз'),
                _Stat(icon: 'ico_star', value: '${player.totalStars}', label: 'звёзд'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final String icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .22), borderRadius: BorderRadius.circular(14)),
        child: Column(
          children: [
            IconLabel(icon, value, size: 26, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class _SectionTabs extends StatelessWidget {
  const _SectionTabs({required this.course, required this.player, required this.selected, required this.onSelect});

  final Course course;
  final PlayerState player;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: course.sections.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final s = course.sections[i];
          final on = i == selected;
          final open = player.sectionUnlocked(s);
          return GestureDetector(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: on ? AppGradients.gold : null,
                color: on ? null : Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: on ? Colors.white : Colors.white24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ArtIcon(open ? s.icon : 'ico_lock', size: 28, fallback: open ? s.emoji : '🔒'),
                  const SizedBox(width: 6),
                  Text(
                    s.title,
                    style: TextStyle(fontWeight: FontWeight.w900, color: on ? AppColors.plum : AppColors.cream),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.section, required this.player});

  final CourseSection section;
  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final total = section.units.fold(0, (a, u) => a + u.lessons.length);
    final done = section.units.fold(0, (a, u) => a + player.unitDone(u));
    final open = player.sectionUnlocked(section);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ArtIcon(section.icon, size: 52, fallback: section.emoji),
              const SizedBox(width: 10),
              Expanded(child: Text(section.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
              if (section.level.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.dusk, borderRadius: BorderRadius.circular(8)),
                  child: Text(section.level, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                ),
            ],
          ),
          Text(section.subtitle, style: const TextStyle(color: AppColors.tuffLight)),
          const SizedBox(height: 10),
          if (open)
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : done / total,
                      minHeight: 8,
                      color: AppColors.mint,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text('$done/$total', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white70)),
              ],
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(
                children: [
                  const ArtIcon('ico_lock', size: 26, fallback: '🔒'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Откроется после ${section.unlockAt} пройденных уроков — осталось '
                      '${section.unlockAt - player.completedLessons}.',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({super.key, required this.unit, required this.player, required this.isCurrent, required this.locked});

  final CourseUnit unit;
  final PlayerState player;
  final bool isCurrent;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final done = player.unitDone(unit);
    final total = unit.lessons.length;
    final complete = done == total;
    final stars = player.unitStars(unit);
    return Opacity(
      opacity: locked ? .45 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap:
            locked
                ? () => ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Раздел откроется после ${unit.section.unlockAt} уроков')))
                : () => Navigator.of(context).push(fadeRoute(UnitScreen(unitId: unit.id))),
        child: GamePanel(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          glow:
              isCurrent
                  ? AppColors.gold
                  : complete
                  ? AppColors.mint
                  : null,
          tint: AppGradients.byName(unit.palette).colors[1],
          child: Row(
            children: [
              ProgressRing(
                value: total == 0 ? 0 : done / total,
                size: 66,
                color: complete ? AppColors.gold : AppColors.mint,
                child: UnitBadge(unit: unit, size: 44, locked: locked),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isCurrent)
                      const Text(
                        'ТЕКУЩАЯ ТЕМА',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900,
                          color: AppColors.gold,
                        ),
                      ),
                    Text(unit.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                    if (unit.subtitle.isNotEmpty)
                      Text(
                        unit.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.tuffLight, fontSize: 13),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: IconLabel(
                              complete ? 'ico_check' : unit.skill.icon,
                              complete ? 'Пройдено' : '$done/$total уроков',
                              size: 18,
                              fallback: unit.skill.emoji,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: complete ? AppColors.mint : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                        if (stars > 0)
                          IconLabel(
                            'ico_star',
                            '$stars',
                            size: 18,
                            gap: 3,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }
}
