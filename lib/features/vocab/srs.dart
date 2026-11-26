import 'dart:math' as math;
import '../../core/l10n/l10n.dart';

/// Spaced repetition for the dictionary: a light SM-2 (Anki-style) scheduler.
///
/// Every word has an interval in days and an "ease". A right answer multiplies
/// the interval by the ease, so a well-known word comes back after 1 → 3 → 7 →
/// 18 → 45 days; a forgotten one drops back to a 10-minute relearning step and
/// becomes a little harder (lower ease) for good.

enum Grade {
  again(L('Не помню', 'Forgot')),
  hard(L('Трудно', 'Hard')),
  good(L('Помню', 'Good')),
  easy(L('Легко', 'Easy'));

  const Grade(this._label);

  final L _label;
  String get label => _label.text;
}

/// How firmly a word sits in memory, derived from its interval.
enum Strength {
  fresh(L('Новое', 'New'), 0),
  learning(L('Учу', 'Learning'), 1),
  familiar(L('Знакомо', 'Familiar'), 2),
  learned(L('Выучено', 'Learned'), 3),
  mastered(L('Навсегда', 'Mastered'), 4);

  const Strength(this._label, this.bars);

  final L _label;
  String get label => _label.text;

  /// Filled segments of the 4-segment strength meter.
  final int bars;
}

class CardProgress {
  const CardProgress({
    required this.interval,
    required this.due,
    this.ease = Srs.startEase,
    this.reps = 0,
    this.lapses = 0,
    this.streak = 0,
  });

  /// Days until the next review (fractional: 0.5 = 12 hours, 0 = relearning).
  final double interval;
  final DateTime due;
  final double ease;

  /// Graded answers so far.
  final int reps;

  /// Times a word already known (interval ≥ 1 day) was forgotten.
  final int lapses;

  /// Right answers in a row.
  final int streak;

  Strength get strength => switch (interval) {
    < 1 => Strength.learning,
    < 7 => Strength.familiar,
    < 21 => Strength.learned,
    _ => Strength.mastered,
  };

  bool isDue(DateTime now) => !due.isAfter(now);

  /// 0..1 — reaches 1 at three weeks, when a word counts as learned for good.
  double get mastery => (interval / 21).clamp(0, 1);

  /// A "leech": forgotten again and again. Goes to the "Трудные слова" deck.
  bool get isHard => (lapses >= 2 && streak < 3) || ease < 1.8;

  Map<String, dynamic> toMap() => {
    'i': interval,
    'd': due.millisecondsSinceEpoch,
    'e': ease,
    'r': reps,
    'l': lapses,
    's': streak,
  };

  factory CardProgress.fromMap(Map<dynamic, dynamic> m) => CardProgress(
    interval: (m['i'] as num).toDouble(),
    due: DateTime.fromMillisecondsSinceEpoch((m['d'] as num).toInt()),
    ease: (m['e'] as num?)?.toDouble() ?? Srs.startEase,
    reps: (m['r'] as num?)?.toInt() ?? 0,
    lapses: (m['l'] as num?)?.toInt() ?? 0,
    streak: (m['s'] as num?)?.toInt() ?? 0,
  );
}

abstract final class Srs {
  static const startEase = 2.5;
  static const minEase = 1.3;
  static const maxEase = 3.2;
  static const maxInterval = 365.0;

  /// A forgotten word comes back after this delay (and again in the same session).
  static const relearn = Duration(minutes: 10);

  /// The next state after answering [p] (null = a brand-new word) with [g].
  static CardProgress review(CardProgress? p, Grade g, DateTime now) {
    final iv = p?.interval ?? 0;
    var ease = p?.ease ?? startEase;
    final double next;
    switch (g) {
      case Grade.again:
        ease -= .2;
        next = 0;
      case Grade.hard:
        ease -= .15;
        next = iv < 1 ? .5 : math.max(1, iv * 1.2);
      case Grade.good:
        next = iv < 1 ? 1 : (iv < 3 ? 3 : iv * ease);
      case Grade.easy:
        ease += .15;
        next = iv < 1 ? 4 : iv * ease * 1.3;
    }
    final interval = math.min(next, maxInterval);
    return CardProgress(
      interval: interval,
      due: interval == 0 ? now.add(relearn) : now.add(Duration(minutes: (interval * 1440).round())),
      ease: ease.clamp(minEase, maxEase),
      reps: (p?.reps ?? 0) + 1,
      lapses: (p?.lapses ?? 0) + (g == Grade.again && iv >= 1 ? 1 : 0),
      streak: g == Grade.again ? 0 : (p?.streak ?? 0) + 1,
    );
  }

  /// Human wait until the next review: "10 мин", "12 ч", "3 дн.", "2 мес."
  static String wait(Duration d) {
    if (d.inMinutes < 60) return tr('${math.max(1, d.inMinutes)} мин', '${math.max(1, d.inMinutes)} min');
    if (d.inHours < 24) return tr('${d.inHours} ч', '${d.inHours} h');
    if (d.inDays < 31) return tr('${d.inDays} дн.', '${d.inDays} d');
    if (d.inDays < 365) return tr('${(d.inDays / 30).round()} мес.', '${(d.inDays / 30).round()} mo');
    return tr('${(d.inDays / 365).toStringAsFixed(1)} г.', '${(d.inDays / 365).toStringAsFixed(1)} y');
  }

  /// "через 3 дн." / "сейчас".
  static String dueLabel(CardProgress p, DateTime now) =>
      p.isDue(now) ? tr('сейчас', 'now') : tr('через ${wait(p.due.difference(now))}', 'in ${wait(p.due.difference(now))}');
}

/// Russian plural: plural(5, 'слово', 'слова', 'слов') → "слов".
String plural(int n, String one, String few, String many) {
  if (L10n.isEn) return n == 1 ? one : many;
  final m10 = n % 10, m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}
