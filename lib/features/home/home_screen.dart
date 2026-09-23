import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/assets/app_assets.dart';
import '../../core/assets/asset_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/game_image.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/routes.dart';
import '../../course/course.dart';
import '../../data/memes.dart';
import '../feed/feed_screen.dart';
import '../memes/meme_collection_screen.dart';
import '../meta/daily_challenge.dart';
import '../meta/player_state.dart';
import '../path/path_screen.dart';
import '../path/unit_screen.dart';
import '../progress/progress_screen.dart';
import '../vocab/vocab_hub_screen.dart';
import '../vocab/vocab_state.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final course = ref.watch(courseProvider).valueOrNull;
    final unit = course == null ? null : player.currentUnitIn(course);
    // Words from each passed lesson join the dictionary's spaced review.
    ref.listen(playerProvider.select((p) => p.completedLessons), (_, _) {
      final c = ref.read(courseProvider).valueOrNull;
      if (c != null) ref.read(vocabProvider.notifier).importLearned(ref.read(playerProvider).learnedItems(c));
    });

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const GameImage(AppAssets.bgHome, kind: PlaceholderKind.background, palette: 'sunset'),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66120B22), Color(0x00120B22), Color(0xCC120B22)],
                stops: [0, .35, 1],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _RoundIcon(
                        icon: Icons.insights_rounded,
                        onTap: () => Navigator.of(context).push(fadeRoute(const ProgressScreen())),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Align(alignment: Alignment.centerLeft, child: _StreakPill(player: player))),
                      const SizedBox(width: 8),
                      CoinBadge(coins: player.coins),
                      const SizedBox(width: 8),
                      _RoundIcon(icon: Icons.settings_rounded, onTap: () => _showSettings(context)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _Logo(),
                  const SizedBox(height: 4),
                  const Text(
                    'Учи современный армянский',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, shadows: kTextShadow),
                  ),
                  const Spacer(),
                  if (unit != null) _CurrentTopicCard(unit: unit, player: player),
                  const SizedBox(height: 12),
                  const _DailyCard(),
                  const SizedBox(height: 16),
                  JuicyButton(
                    label: player.completedLessons == 0 ? 'НАЧАТЬ' : 'ПРОДОЛЖИТЬ',
                    icon: Icons.play_arrow_rounded,
                    height: 66,
                    fontSize: 24,
                    expand: true,
                    onTap: () => Navigator.of(context).push(fadeRoute(const FeedScreen())),
                  ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.03, duration: 900.ms),
                  const SizedBox(height: 14),
                  const _VocabButton(),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: JuicyButton(
                          label: 'Путь изучения',
                          icon: Icons.route_rounded,
                          gradient: const LinearGradient(colors: [Color(0xFF9CC3DE), Color(0xFF5E8FBF)]),
                          shadow: const Color(0xFF2F5478),
                          textColor: Colors.white,
                          fontSize: 16,
                          height: 50,
                          expand: true,
                          onTap: () => Navigator.of(context).push(fadeRoute(const PathScreen())),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: JuicyButton(
                          label: '${player.memes.length}/${memeCatalog.length}',
                          icon: Icons.collections_rounded,
                          gradient: const LinearGradient(colors: [Color(0xFFFF8FB1), Color(0xFFE0567A)]),
                          shadow: const Color(0xFF8E2A4A),
                          textColor: Colors.white,
                          fontSize: 16,
                          height: 50,
                          expand: true,
                          onTap: () => Navigator.of(context).push(fadeRoute(const MemeCollectionScreen())),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.plum,
      builder:
          (_) => Consumer(
            builder: (context, ref, _) {
              final p = ref.watch(playerProvider);
              final n = ref.read(playerProvider.notifier);
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Настройки', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    SwitchListTile(value: p.sound, onChanged: (_) => n.toggleSound(), title: const Text('Звук')),
                    SwitchListTile(
                      value: p.haptics,
                      onChanged: (_) => n.toggleHaptics(),
                      title: const Text('Вибрация'),
                    ),
                    SwitchListTile(
                      value: p.calmMode,
                      onChanged: (_) => n.toggleCalmMode(),
                      title: const Text('Спокойный режим'),
                      subtitle: const Text('Без таймеров — учись в своём темпе'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.restart_alt_rounded, color: AppColors.danger),
                      title: const Text('Сбросить прогресс'),
                      subtitle: Text('Ассетов найдено: ${AssetRegistry.instance.count}'),
                      onTap: () {
                        n.resetProgress();
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              );
            },
          ),
    );
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.player});

  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final streak = player.liveStreak(DateTime.now());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.plum.withValues(alpha: .8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: IconLabel(
        'ico_flame',
        '$streak · ур. ${player.level}',
        size: 22,
        fallback: '🔥',
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _CurrentTopicCard extends StatelessWidget {
  const _CurrentTopicCard({required this.unit, required this.player});

  final CourseUnit unit;
  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final done = player.unitDone(unit);
    final total = unit.lessons.length;
    final next = player.nextLesson(unit);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(fadeRoute(UnitScreen(unitId: unit.id))),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          children: [
            ProgressRing(value: total == 0 ? 0 : done / total, size: 56, child: UnitBadge(unit: unit, size: 38)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ТЕКУЩАЯ ТЕМА',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w900,
                      color: AppColors.gold,
                    ),
                  ),
                  Text(
                    unit.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  IconLabel(
                    next == null ? 'ico_check' : next.kind.icon,
                    next == null ? 'Тема пройдена — повторяй!' : 'Далее: ${next.title} · $done/$total',
                    size: 18,
                    fallback: next?.kind.emoji ?? '✓',
                    style: const TextStyle(fontSize: 13, color: AppColors.tuffLight),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white70),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    if (AssetRegistry.instance.has(AppAssets.uiLogo)) {
      return const SizedBox(height: 120, child: GameImage(AppAssets.uiLogo, fit: BoxFit.contain));
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ShaderMask(
        shaderCallback: (r) => AppGradients.gold.createShader(r),
        child: const Text(
          'AybBen',
          style: TextStyle(
            fontSize: 68,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: 1,
            shadows: [Shadow(color: Color(0xFFFFE08A), blurRadius: 24)],
          ),
        ),
      ),
    ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 2400.ms, delay: 1200.ms, color: Colors.white);
  }
}

class _DailyCard extends ConsumerStatefulWidget {
  const _DailyCard();

  @override
  ConsumerState<_DailyCard> createState() => _DailyCardState();
}

class _DailyCardState extends ConsumerState<_DailyCard> {
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final daily = ref.watch(dailyChallengeProvider);
    final player = ref.watch(playerProvider);
    final progress = player.dailyProgress(daily).clamp(0, daily.target);
    final done = progress >= daily.target;
    final left = DailyChallenge.timeUntilReset(DateTime.now());
    final canClaim = done && !player.dailyClaimed;

    Widget chest = SizedBox(
      width: 70,
      height: 70,
      child: GameImage(AppAssets.uiChest, fit: BoxFit.contain, emoji: player.dailyClaimed ? '✅' : '🎁', shimmer: false),
    );
    if (canClaim) {
      chest = chest.animate(onPlay: (c) => c.repeat()).shake(hz: 3, duration: 900.ms).then(delay: 600.ms);
    }

    return GestureDetector(
      onTap: canClaim ? _claim : null,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cream.withValues(alpha: .93),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: canClaim ? AppColors.gold : Colors.white, width: canClaim ? 3 : 2),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Daily Challenge',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.plum),
                        ),
                      ),
                      const Icon(Icons.timer_outlined, size: 16, color: AppColors.dusk),
                      Text(
                        ' ${left.inHours}ч ${left.inMinutes % 60}м',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.dusk),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(daily.title, style: const TextStyle(color: AppColors.plum, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress / daily.target,
                      minHeight: 12,
                      color: AppColors.apricot,
                      backgroundColor: AppColors.tuff.withValues(alpha: .4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (player.dailyClaimed)
                          const TextSpan(text: 'Награда получена — приходи завтра!')
                        else ...[
                          TextSpan(
                            text:
                                canClaim
                                    ? 'Тапни, чтобы открыть сундук! '
                                    : '$progress / ${daily.target}   ·   награда ',
                          ),
                          const WidgetSpan(alignment: PlaceholderAlignment.middle, child: CoinIcon(size: 15)),
                          TextSpan(text: ' ${daily.reward}${canClaim ? '' : ' + мемасик'}'),
                        ],
                      ],
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: canClaim ? AppColors.pomegranate : AppColors.dusk,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            chest,
          ],
        ),
      ),
    );
  }

  void _claim() {
    final r = ref.read(playerProvider.notifier).claimDaily();
    if (r == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('+${r.coins} монет${r.newMeme != null ? ' и мемасик «${r.newMeme!.armenian}»' : ''}!')),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.plum.withValues(alpha: .8),
      shape: const CircleBorder(side: BorderSide(color: AppColors.gold, width: 2)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, color: AppColors.cream)),
      ),
    );
  }
}

/// "Словарь" with a badge of words due for review.
class _VocabButton extends ConsumerWidget {
  const _VocabButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final due = ref.watch(vocabProvider.select((s) => s.cards.values.where((p) => p.isDue(now)).length));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        JuicyButton(
          label: 'Словарь',
          icon: Icons.menu_book_rounded,
          gradient: const LinearGradient(colors: [Color(0xFF7BE0A8), Color(0xFF1F9A5A)]),
          shadow: const Color(0xFF14613A),
          textColor: Colors.white,
          fontSize: 16,
          height: 50,
          expand: true,
          onTap: () => Navigator.of(context).push(fadeRoute(const VocabHubScreen())),
        ),
        if (due > 0)
          Positioned(
            right: -4,
            top: -8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.pomegranate,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text('$due', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
            ),
          ),
      ],
    );
  }
}
