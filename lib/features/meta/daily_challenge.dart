/// Daily Challenge: one goal per calendar day, picked deterministically from
/// the date so every player gets the same task on the same day.
enum DailyGoal { winGames, reachCombo, earnCoins }

class DailyChallenge {
  const DailyChallenge(this.goal, this.target, this.reward);

  final DailyGoal goal;
  final int target;
  final int reward;

  String get title => switch (goal) {
    DailyGoal.winGames => 'Пройди $target мини-игр',
    DailyGoal.reachCombo => 'Собери комбо x$target',
    DailyGoal.earnCoins => 'Заработай $target монет',
  };

  static const _pool = [
    DailyChallenge(DailyGoal.winGames, 5, 150),
    DailyChallenge(DailyGoal.reachCombo, 8, 200),
    DailyChallenge(DailyGoal.earnCoins, 300, 150),
    DailyChallenge(DailyGoal.winGames, 8, 250),
    DailyChallenge(DailyGoal.reachCombo, 12, 300),
  ];

  static DailyChallenge forDate(DateTime d) {
    final dayOfYear = d.difference(DateTime(d.year)).inDays;
    return _pool[dayOfYear % _pool.length];
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Duration timeUntilReset(DateTime now) => DateTime(now.year, now.month, now.day + 1).difference(now);
}
