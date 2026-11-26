import 'dart:math' as math;
import '../core/l10n/l10n.dart';

/// How hard a mini-game plays, derived from the player's progress.
///
/// Beginners get no countdown and no time penalties; the pressure grows
/// only as the player completes lessons. Failing the same lesson again and
/// again softens it (assist), and the "calm mode" setting turns timers off.
class Difficulty {
  const Difficulty({
    required this.tier,
    this.timeScale = 1,
    this.penaltyScale = 1,
    this.untimed = false,
    this.hints = false,
    this.assisted = false,
  });

  /// 0 = новичок … 4 = легенда.
  final int tier;

  /// Multiplies every time budget: the countdown, enemy walk time, pop and
  /// QTE windows. > 1 means more time.
  final double timeScale;

  /// Multiplies time penalties for mistakes (0 = no penalty).
  final double penaltyScale;

  /// No global countdown at all.
  final bool untimed;

  /// Show extra help: ghost letters, transliteration everywhere.
  final bool hints;

  /// Softened because the player failed this lesson before.
  final bool assisted;

  /// Full-speed profile — what the handcrafted levels were tuned for.
  static const standard = Difficulty(tier: 4);

  static List<String> get tierNames => [tr('Новичок', 'Newbie'), tr('Ученик', 'Learner'), tr('Знаток', 'Adept'), tr('Мастер', 'Master'), tr('Легенда', 'Legend')];

  /// Lessons completed to reach each tier.
  static const tierThresholds = [0, 6, 20, 50, 100];

  String get label => tierNames[tier];

  static int tierFor(int completedLessons) {
    var t = 0;
    for (var i = 0; i < tierThresholds.length; i++) {
      if (completedLessons >= tierThresholds[i]) t = i;
    }
    return t;
  }

  /// [completedLessons] — total lessons finished, [fails] — failed attempts on
  /// this very lesson since its last win, [calm] — the calm-mode setting.
  factory Difficulty.forProgress({required int completedLessons, int fails = 0, bool calm = false}) {
    final tier = tierFor(completedLessons);
    var (scale, penalty, untimed, hints) = switch (tier) {
      0 => (2.2, 0.0, true, true),
      1 => (1.8, .5, false, true),
      2 => (1.45, .75, false, true),
      3 => (1.2, 1.0, false, false),
      _ => (1.0, 1.0, false, false),
    };
    final assisted = fails > 0;
    if (assisted) {
      scale *= 1 + .25 * math.min(fails, 3);
      penalty *= .5;
      hints = true;
      if (fails >= 3) untimed = true;
    }
    if (calm) {
      untimed = true;
      penalty = 0;
      scale = math.max(scale, 1.6);
    }
    return Difficulty(
      tier: tier,
      timeScale: scale,
      penaltyScale: penalty,
      untimed: untimed,
      hints: hints,
      assisted: assisted,
    );
  }
}
