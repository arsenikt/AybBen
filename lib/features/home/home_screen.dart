import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/assets/app_assets.dart';
import '../../core/assets/asset_registry.dart';
import '../../core/audio/voice.dart';
import '../../core/backup/backup.dart';
import '../../core/backup/backup_screen.dart';
import '../../core/update/app_update.dart';
import '../../core/update/update_dialog.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/game_image.dart';
import '../../core/widgets/glass.dart';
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
import '../theater/theater_screen.dart';
import '../vocab/vocab_hub_screen.dart';
import '../vocab/vocab_state.dart';
import '../../core/l10n/l10n.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _updateTimer = Timer(const Duration(seconds: 2), _onStart);
  }

  /// One prompt per launch at most: a restore offer, an update, or a backup reminder.
  Future<void> _onStart() async {
    final backup = ref.read(backupProvider);
    if (await backup.takeWelcome()) {
      if (mounted) {
        await _offerBackup(
          title: tr('Уже играли в AybBen?', 'Played AybBen before?'),
          text: tr('Если у вас есть файл резервной копии, восстановите прогресс.', 'If you have a backup file, restore your progress.'),
          action: tr('Восстановить', 'Restore'),
        );
      }
      return;
    }
    if (await _checkForUpdates() || !mounted || !backup.reminderDue()) return;
    await backup.snooze();
    if (!mounted) return;
    await _offerBackup(
      title: tr('Сохраните прогресс', 'Save your progress'),
      text: tr('Сделайте резервную копию, чтобы не потерять уроки и словари.', 'Make a backup so your lessons and dictionaries are safe.'),
      action: tr('К копии', 'Back up'),
    );
  }

  Future<void> _offerBackup({required String title, required String text, required String action}) async {
    final open = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(title),
            content: Text(text),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Позже', 'Later'))),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
            ],
          ),
    );
    if (open == true && mounted) await openBackupScreen(Navigator.of(context));
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  /// True when the update dialog was shown.
  Future<bool> _checkForUpdates() async {
    final notifier = ref.read(updateProvider.notifier);
    await notifier.initVersion();
    final skipped = ref.read(playerProvider).skippedUpdateVersion;
    final release = await notifier.checkAutomatically(skippedVersion: skipped);
    if (!mounted || release == null) return false;
    final current = ref.read(updateProvider).currentVersion;
    if (current == null) return false;
    await showUpdateDialog(context, release: release, currentVersion: current);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(playerProvider);
    final course = ref.watch(courseProvider).valueOrNull;
    final unit = course == null ? null : player.currentUnitIn(course);
    // Words from each passed lesson join the dictionary's spaced review.
    ref.listen(playerProvider.select((p) => p.completedLessons), (_, _) {
      final c = ref.read(courseProvider).valueOrNull;
      if (c != null) ref.read(vocabProvider.notifier).importLearned(ref.read(playerProvider).learnedItems(c));
    });
    final pal = context.pal;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const GameImage(AppAssets.bgHome, kind: PlaceholderKind.background, palette: 'sunset'),
          // The sky stays clear in the middle; the top bar and the cards at the bottom get a wash.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  pal.scrim.withValues(alpha: pal.isDark ? .45 : .55),
                  pal.scrim.withValues(alpha: pal.isDark ? .05 : .12),
                  pal.scrim.withValues(alpha: pal.isDark ? .55 : .6),
                  pal.scrim.withValues(alpha: pal.isDark ? .9 : .92),
                ],
                stops: const [0, .3, .55, 1],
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
                        tooltip: tr('Мой прогресс', 'My progress'),
                        onTap: () => Navigator.of(context).push(fadeRoute(const ProgressScreen())),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Align(alignment: Alignment.centerLeft, child: _StreakPill(player: player))),
                      const SizedBox(width: 6),
                      CoinBadge(coins: player.coins),
                      const SizedBox(width: 6),
                      const _ThemeToggle(),
                      const SizedBox(width: 6),
                      _RoundIcon(
                        icon: Icons.settings_rounded,
                        tooltip: tr('Настройки', 'Settings'),
                        onTap: () => _showSettings(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _Logo(),
                  const SizedBox(height: 4),
                  Glass(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    child: Text(
                      tr('Учи современный армянский', 'Learn modern Armenian'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pal.text),
                    ),
                  ),
                  const Spacer(),
                  if (unit != null) _CurrentTopicCard(unit: unit, player: player),
                  const SizedBox(height: 12),
                  const _DailyCard(),
                  const SizedBox(height: 16),
                  JuicyButton(
                    label: player.completedLessons == 0 ? tr('НАЧАТЬ', 'START') : tr('ПРОДОЛЖИТЬ', 'CONTINUE'),
                    icon: Icons.play_arrow_rounded,
                    height: 66,
                    fontSize: 24,
                    expand: true,
                    onTap: () => Navigator.of(context).push(fadeRoute(const FeedScreen())),
                  ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.03, duration: 900.ms),
                  const SizedBox(height: 14),
                  const _VocabButton(),
                  const SizedBox(height: 10),
                  JuicyButton(
                    label: tr('Театр языка', 'Language Theatre'),
                    icon: Icons.theater_comedy_rounded,
                    gradient: const LinearGradient(colors: [Color(0xFF8E5BC0), Color(0xFF5B3A8E)]),
                    shadow: const Color(0xFF3A2362),
                    textColor: Colors.white,
                    fontSize: 16,
                    height: 50,
                    padding: 12,
                    expand: true,
                    onTap: () => Navigator.of(context).push(fadeRoute(const TheaterScreen())),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: JuicyButton(
                          label: tr('Путь изучения', 'Learning path'),
                          icon: Icons.route_rounded,
                          gradient: const LinearGradient(colors: [Color(0xFF5E97CC), Color(0xFF3A6AA3)]),
                          shadow: const Color(0xFF2F5478),
                          textColor: Colors.white,
                          fontSize: 16,
                          height: 50,
                          padding: 12,
                          expand: true,
                          onTap: () => Navigator.of(context).push(fadeRoute(const PathScreen())),
                        ),
                      ),
                      const SizedBox(width: 10),
                      JuicyButton(
                        label: '${player.memes.length}/${memeCatalog.length}',
                        icon: Icons.collections_rounded,
                        gradient: const LinearGradient(colors: [Color(0xFFEC6F95), Color(0xFFC23A62)]),
                        shadow: const Color(0xFF8E2A4A),
                        textColor: Colors.white,
                        fontSize: 16,
                        height: 50,
                        padding: 16,
                        onTap: () => Navigator.of(context).push(fadeRoute(const MemeCollectionScreen())),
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
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder:
          (_) => Consumer(
            builder: (context, ref, _) {
              final p = ref.watch(playerProvider);
              final n = ref.read(playerProvider.notifier);
              final pal = context.pal;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('Настройки', 'Settings'), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    ListTile(
                      leading: Icon(Icons.palette_rounded, color: pal.accent),
                      title: Text(tr('Оформление', 'Appearance')),
                      subtitle: Text(tr('Светлое, тёмное или как в телефоне', 'Light, dark or same as your phone')),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SegmentedButton<ThemeMode>(
                        segments: [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text(tr('Авто', 'Auto')),
                            icon: Icon(Icons.brightness_auto_rounded),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text(tr('Светлое', 'Light')),
                            icon: Icon(Icons.light_mode_rounded),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text(tr('Тёмное', 'Dark')),
                            icon: Icon(Icons.dark_mode_rounded),
                          ),
                        ],
                        selected: {p.themeMode},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => n.setThemeMode(v.first),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      leading: Icon(Icons.translate_rounded, color: pal.accent),
                      title: Text(tr('Язык', 'Language')),
                      subtitle: Text(tr('Интерфейс и переводы. «Авто» — как в системе', 'Interface and translations. “Auto” follows your device')),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SegmentedButton<LanguagePref>(
                        segments: [
                          ButtonSegment(value: LanguagePref.system, label: Text(tr('Авто', 'Auto'))),
                          const ButtonSegment(value: LanguagePref.ru, label: Text('Русский')),
                          const ButtonSegment(value: LanguagePref.en, label: Text('English')),
                        ],
                        selected: {p.language},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) {
                          // The app restarts its screens in the new language.
                          Navigator.pop(context);
                          n.setLanguage(v.first);
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      leading: Icon(Icons.record_voice_over_rounded, color: pal.accent),
                      title: Text(tr('Голос озвучки', 'Voice')),
                      subtitle: Text(tr('Кто читает армянские буквы, слова и фразы', 'Who reads Armenian letters, words and phrases')),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SegmentedButton<VoiceGender>(
                        segments: [
                          for (final v in VoiceGender.values)
                            ButtonSegment(
                              value: v,
                              label: Text(v.label),
                              icon: Icon(v == VoiceGender.female ? Icons.face_3_rounded : Icons.face_rounded),
                            ),
                        ],
                        selected: {p.voice},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) {
                          n.setVoice(v.first);
                          VoiceService.instance.speak(VoiceService.sample);
                        },
                      ),
                    ),
                    SwitchListTile(
                      value: p.autoSpeak,
                      onChanged: (_) => n.toggleAutoSpeak(),
                      title: Text(tr('Автоозвучка', 'Auto-play audio')),
                      subtitle: Text(tr('Новые слова звучат сами. Кнопка 🔊 работает всегда', 'New words are read aloud. The 🔊 button always works')),
                    ),
                    SwitchListTile(
                      value: p.sound,
                      onChanged: (_) => n.toggleSound(),
                      title: Text(tr('Звуковые эффекты', 'Sound effects')),
                    ),
                    SwitchListTile(
                      value: p.haptics,
                      onChanged: (_) => n.toggleHaptics(),
                      title: Text(tr('Вибрация', 'Vibration')),
                    ),
                    SwitchListTile(
                      value: p.calmMode,
                      onChanged: (_) => n.toggleCalmMode(),
                      title: Text(tr('Спокойный режим', 'Calm mode')),
                      subtitle: Text(tr('Без таймеров — учись в своём темпе', 'No timers, learn at your own pace')),
                    ),
                    ListTile(
                      leading: Icon(Icons.save_rounded, color: pal.accent),
                      title: Text(tr('Резервная копия', 'Backup')),
                      subtitle: Text(tr('Сохранить прогресс в файл и восстановить', 'Save your progress to a file and restore it')),
                      onTap: () {
                        openBackupScreen(Navigator.of(context)..pop());
                      },
                    ),
                    _SettingsUpdateTile(parentContext: context),
                    ListTile(
                      leading: Icon(Icons.restart_alt_rounded, color: pal.danger),
                      title: Text(tr('Сбросить прогресс', 'Reset progress')),
                      subtitle: Text(tr('Ассетов найдено: ${AssetRegistry.instance.count}', 'Assets found: ${AssetRegistry.instance.count}')),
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
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
      decoration: BoxDecoration(
        color: pal.glassStrong,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.goldDeep, width: 2),
      ),
      child: IconLabel(
        'ico_flame',
        tr('$streak · ур. ${player.level}', '$streak · lv. ${player.level}'),
        size: 22,
        gap: 3,
        fallback: '🔥',
        style: TextStyle(fontWeight: FontWeight.w900, color: pal.text),
      ),
    );
  }
}

/// The topic "Продолжить" leads to, on its own scene.
class _CurrentTopicCard extends StatelessWidget {
  const _CurrentTopicCard({required this.unit, required this.player});

  final CourseUnit unit;
  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final done = player.unitDone(unit);
    final total = unit.lessons.length;
    final next = player.nextLesson(unit);
    final pal = context.pal;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(fadeRoute(UnitScreen(unitId: unit.id))),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.goldDeep.withValues(alpha: .7), width: 1.5),
          boxShadow: [BoxShadow(color: pal.shadow, blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Stack(
          children: [
            Positioned.fill(child: TopicScene(scene: unit.background, fade: .55)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ProgressRing(value: total == 0 ? 0 : done / total, size: 56, child: UnitBadge(unit: unit, size: 38)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('ТЕКУЩАЯ ТЕМА', 'CURRENT TOPIC'),
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w900,
                            color: pal.accent,
                          ),
                        ),
                        Text(
                          unit.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: pal.text),
                        ),
                        IconLabel(
                          next == null ? 'ico_check' : next.kind.icon,
                          next == null ? tr('Тема пройдена — повторяй!', 'Topic complete, keep reviewing!') : tr('Далее: ${next.title} · $done/$total', 'Next: ${next.title} · $done/$total'),
                          size: 18,
                          fallback: next?.kind.emoji ?? '✓',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: pal.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(color: pal.glassStrong, shape: BoxShape.circle),
                    child: Icon(Icons.chevron_right_rounded, color: pal.text),
                  ),
                ],
              ),
            ),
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
    final pal = context.pal;

    Widget chest = SizedBox(
      width: 70,
      height: 70,
      child: GameImage(AppAssets.uiChest, fit: BoxFit.contain, emoji: player.dailyClaimed ? '✅' : '🎁', shimmer: false),
    );
    if (canClaim) {
      chest = chest.animate(onPlay: (c) => c.repeat()).shake(hz: 3, duration: 900.ms).then(delay: 600.ms);
    }

    // A cream "paper" card in both themes: ink text, readable on any art.
    return GestureDetector(
      onTap: canClaim ? _claim : null,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: canClaim ? AppColors.gold : (pal.isDark ? Colors.white : AppColors.goldDeep.withValues(alpha: .5)),
            width: canClaim ? 3 : 2,
          ),
          boxShadow: [BoxShadow(color: pal.shadow, blurRadius: 16, offset: const Offset(0, 6))],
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
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Daily Challenge',
                            maxLines: 1,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.timer_outlined, size: 16, color: AppColors.dusk),
                      Text(
                        tr(' ${left.inHours}ч ${left.inMinutes % 60}м', ' ${left.inHours}h ${left.inMinutes % 60}m'),
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.dusk),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(daily.title, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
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
                          TextSpan(text: tr('Награда получена — приходи завтра!', 'Reward claimed, come back tomorrow!'))
                        else ...[
                          TextSpan(
                            text:
                                canClaim
                                    ? tr('Тапни, чтобы открыть сундук! ', 'Tap to open the chest! ')
                                    : tr('$progress / ${daily.target}   ·   награда ', '$progress / ${daily.target}   ·   reward '),
                          ),
                          const WidgetSpan(alignment: PlaceholderAlignment.middle, child: CoinIcon(size: 15)),
                          TextSpan(text: tr(' ${daily.reward}${canClaim ? '' : ' + мемасик'}', ' ${daily.reward}${canClaim ? '' : ' + a meme'}')),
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
      SnackBar(content: Text(tr('+${r.coins} монет${r.newMeme != null ? ' и мемасик «${r.newMeme!.armenian}»' : ''}!', '+${r.coins} coins${r.newMeme != null ? ' and the meme “${r.newMeme!.armenian}”' : ''}!'))),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap, this.tooltip});

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final button = Material(
      color: pal.glassStrong,
      shape: const CircleBorder(side: BorderSide(color: AppColors.goldDeep, width: 2)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(8), child: Icon(icon, color: pal.text)),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// Sun / moon: flips between the light and the dark look (the settings also have "Авто").
class _ThemeToggle extends ConsumerWidget {
  const _ThemeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.pal.isDark;
    return _RoundIcon(
      icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
      tooltip: dark ? tr('Светлое оформление', 'Light theme') : tr('Тёмное оформление', 'Dark theme'),
      onTap: () => ref.read(playerProvider.notifier).setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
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
          label: tr('Словарь', 'Dictionary'),
          icon: Icons.menu_book_rounded,
          gradient: const LinearGradient(colors: [Color(0xFF34A96B), Color(0xFF177043)]),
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
              child: Text(
                '$due',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class _SettingsUpdateTile extends ConsumerWidget {
  const _SettingsUpdateTile({required this.parentContext});

  final BuildContext parentContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pal = context.pal;
    final st = ref.watch(updateProvider);
    final available = st.availableRelease;
    final ver = st.currentVersion?.display ?? kFallbackAppVersion;

    if (st.currentVersion == null) {
      Future.microtask(() => ref.read(updateProvider.notifier).initVersion());
    }

    return ListTile(
      leading: Icon(
        available != null ? Icons.system_update_rounded : Icons.update_rounded,
        color: available != null ? AppColors.apricot : pal.accent,
      ),
      title: Text(
        available != null
            ? tr('Доступно обновление ${available.tagName}', 'Update ${available.tagName} available')
            : tr('Проверить обновления', 'Check for updates'),
      ),
      subtitle: Text(
        tr('Текущая версия: $ver', 'Current version: $ver'),
      ),
      trailing:
          st.isChecking
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : (available != null
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.apricot,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'NEW',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    )
                  : null),
      onTap:
          st.isChecking
              ? null
              : () async {
                final res = await ref.read(updateProvider.notifier).checkNow();
                if (!context.mounted) return;
                if (res.status == UpdateStatus.updateAvailable && res.release != null) {
                  Navigator.of(context).pop();
                  if (parentContext.mounted) {
                    await showUpdateDialog(
                      parentContext,
                      release: res.release!,
                      currentVersion: res.currentVersion,
                    );
                  }
                } else {
                  final msg =
                      res.status == UpdateStatus.upToDate
                          ? tr('У вас последняя версия ($ver)', 'You have the latest version ($ver)')
                          : (res.errorMessage ?? tr('Ошибка проверки обновлений', 'Update check failed'));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                }
              },
    );
  }
}
