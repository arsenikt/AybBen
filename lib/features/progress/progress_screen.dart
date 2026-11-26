import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/routes.dart';
import '../../course/course.dart';
import '../../data/armenian_alphabet.dart';
import '../../engine/difficulty.dart';
import '../meta/daily_challenge.dart';
import '../meta/player_state.dart';
import '../../core/l10n/l10n.dart';

/// Detailed progress: level, weekly activity, skills, sections, difficulty.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final course = ref.watch(courseProvider).valueOrNull;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(tr('Мой прогресс', 'My progress'), style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ScreenBackdrop(dim: .66, soft: true),
          SafeArea(
            child:
                course == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                      children: [
                        _LevelCard(player: player),
                        const SizedBox(height: 14),
                        _Card(title: tr('Активность за неделю', 'This week'), child: _WeekChart(player: player)),
                        const SizedBox(height: 14),
                        _StatsGrid(player: player, course: course),
                        const SizedBox(height: 14),
                        _Card(
                          title: tr('Навыки', 'Skills'),
                          child: Column(
                            children: [
                              for (final s in Skill.values)
                                _Bar(icon: s.icon, label: s.label, value: player.skillProgress(course, s)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _Card(
                          title: tr('Разделы курса', 'Course sections'),
                          child: Column(
                            children: [
                              for (final sec in course.sections)
                                _Bar(
                                  icon: player.sectionUnlocked(sec) ? sec.icon : 'ico_lock',
                                  label: sec.title,
                                  value: _sectionProgress(player, sec),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _DifficultyCard(player: player),
                      ].animate(interval: 60.ms).fadeIn(duration: 250.ms).slideY(begin: .05, end: 0),
                    ),
          ),
        ],
      ),
    );
  }

  static double _sectionProgress(PlayerState p, CourseSection s) {
    final total = s.units.fold(0, (a, u) => a + u.lessons.length);
    final done = s.units.fold(0, (a, u) => a + p.unitDone(u));
    return total == 0 ? 0 : done / total;
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GamePanel(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: context.pal.accent)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.player});

  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final streak = player.liveStreak(DateTime.now());
    // White text on the warm gradient in both themes; the gradient ends before apricot gets too light.
    const white = TextStyle(color: Colors.white, shadows: [Shadow(color: Color(0x55000000), blurRadius: 4)]);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF4E3162), Color(0xFFA2445F), Color(0xFFD9793A)]),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Row(
        children: [
          ProgressRing(
            value: player.levelProgress,
            size: 92,
            stroke: 8,
            color: AppColors.gold,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('уровень', 'level'), style: white.copyWith(fontSize: 11, fontWeight: FontWeight.w700)),
                Text('${player.level}', style: white.copyWith(fontSize: 32, fontWeight: FontWeight.w900, height: 1)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${player.xp} XP', style: white.copyWith(fontSize: 26, fontWeight: FontWeight.w900)),
                Text(
                  tr('ещё ${PlayerState.xpForLevel(player.level + 1) - player.xp} XP до уровня ${player.level + 1}', '${PlayerState.xpForLevel(player.level + 1) - player.xp} XP more to level ${player.level + 1}'),
                  style: white.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                IconLabel(
                  'ico_flame',
                  streak > 0 ? tr('$streak дн. подряд · рекорд ${player.bestStreak}', '$streak-day streak · best ${player.bestStreak}') : tr('Сыграй сегодня — начни серию!', 'Play today to start a streak!'),
                  size: 22,
                  maxLines: 2,
                  fallback: '🔥',
                  style: white.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Single-series bar chart of XP per day for the last 7 days. Tap a bar to
/// see its value; today's value is labelled by default.
class _WeekChart extends StatefulWidget {
  const _WeekChart({required this.player});

  final PlayerState player;

  @override
  State<_WeekChart> createState() => _WeekChartState();
}

class _WeekChartState extends State<_WeekChart> {
  static List<String> get _days => [tr('Пн', 'Mon'), tr('Вт', 'Tue'), tr('Ср', 'Wed'), tr('Чт', 'Thu'), tr('Пт', 'Fri'), tr('Сб', 'Sat'), tr('Вс', 'Sun')];
  int _selected = 6;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final values = [for (final d in days) widget.player.activity[DailyChallenge.dateKey(d)] ?? 0];
    final maxV = math.max(values.reduce(math.max), 1);
    final total = values.fold(0, (a, b) => a + b);
    final pal = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('$total XP за 7 дней', '$total XP in 7 days'), style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _selected = i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 18,
                          child:
                              i == _selected
                                  ? Text(
                                    '${values[i]}',
                                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: pal.text),
                                  )
                                  : null,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: values[i] / maxV),
                            duration: Duration(milliseconds: 500 + 60 * i),
                            curve: Curves.easeOutCubic,
                            builder:
                                (context, f, _) => Container(
                                  height: math.max(3, 100 * f),
                                  decoration: BoxDecoration(
                                    color:
                                        values[i] == 0
                                            ? pal.track
                                            : AppColors.mint.withValues(alpha: i == _selected ? 1 : .7),
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _days[days[i].weekday - 1],
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == 6 ? FontWeight.w900 : FontWeight.w600,
                            color: i == 6 ? pal.text : pal.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.player, required this.course});

  final PlayerState player;
  final Course course;

  @override
  Widget build(BuildContext context) {
    final letters = player.learnedItems(course, letters: true).length;
    final tiles = [
      ('ico_check', '${player.completedLessons}/${course.lessonCount}', tr('уроков', 'lessons')),
      ('ico_books', '${player.learnedItems(course).length}', tr('слов и фраз', 'words & phrases')),
      ('ico_s_alphabet', '$letters/${armenianAlphabet.length}', tr('букв', 'letters')),
      ('ico_star', '${player.totalStars}', tr('звёзд', 'stars')),
      ('ico_k_boss', '${player.wins}', tr('побед', 'wins')),
      ('ico_bolt', 'x${player.bestCombo}', tr('лучшее комбо', 'best combo')),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: .95,
      children: [
        for (final (icon, value, label) in tiles)
          // Plain tiles: at this size the ornamental corners would sit on the text.
          GamePanel(
            ornate: false,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ArtIcon(icon, size: 38),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: context.pal.text),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.pal.textMuted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.icon, required this.label, required this.value});

  final String icon;
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ArtIcon(icon, size: 26),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: pal.text))),
              Text('${(value * 100).round()}%', style: TextStyle(fontWeight: FontWeight.w900, color: pal.text)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder:
                  (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 10,
                    color: AppColors.apricot,
                    backgroundColor: pal.track,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DifficultyCard extends StatelessWidget {
  const _DifficultyCard({required this.player});

  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final d = Difficulty.forProgress(completedLessons: player.completedLessons, calm: player.calmMode);
    final nextTier = d.tier + 1 < Difficulty.tierThresholds.length ? Difficulty.tierThresholds[d.tier + 1] : null;
    final timer =
        d.untimed
            ? tr('без таймера', 'no timer')
            : tr('времени ×${d.timeScale.toStringAsFixed(d.timeScale == d.timeScale.roundToDouble() ? 0 : 2)}', 'time ×${d.timeScale.toStringAsFixed(d.timeScale == d.timeScale.roundToDouble() ? 0 : 2)}');
    return _Card(
      title: tr('Сложность: ${d.label}', 'Difficulty: ${d.label}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconLabel(
            player.calmMode || d.untimed ? 'ico_calm' : 'ico_timer',
            player.calmMode
                ? tr('Включён спокойный режим — таймеров нет совсем.', 'Calm mode is on: no timers at all.')
                : tr('Сейчас: $timer${d.hints ? ', с подсказками' : ''}.', 'Now: $timer${d.hints ? ', with hints' : ''}.'),
            size: 24,
            maxLines: 2,
            style: TextStyle(fontWeight: FontWeight.w700, color: context.pal.text),
          ),
          const SizedBox(height: 6),
          Text(
            nextTier == null
                ? tr('Максимальный темп — ты легенда!', 'Top speed. You are a legend!')
                : tr('Темп растёт вместе с тобой: следующий уровень сложности после $nextTier уроков '
                    '(осталось ${nextTier - player.completedLessons}). Если урок не выходит, '
                    'каждая новая попытка даёт больше времени.', 'The pace grows with you: the next difficulty level comes after $nextTier lessons ' '(${nextTier - player.completedLessons} to go). If a lesson is not working out, ' 'every new try gives you more time.'),
            style: TextStyle(color: context.pal.textMuted, height: 1.35),
          ),
        ],
      ),
    );
  }
}
