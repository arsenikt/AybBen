import 'dart:math' as math;
import 'dart:ui' show Locale;

import 'package:flutter/material.dart' show ThemeMode, WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/audio/sfx.dart';
import '../../core/l10n/l10n.dart';
import '../../core/audio/voice.dart';
import '../../course/course.dart';
import '../../course/lesson_generator.dart';
import '../../data/memes.dart';
import '../../engine/difficulty.dart';
import '../../engine/mini_game_controller.dart';
import 'daily_challenge.dart';

const kPlayerBox = 'player';

/// Where a play's stars live among the lessons.
String theaterLessonId(String playId) => 'theater.$playId';

/// Everything persisted about the player. Stored as a plain map in Hive,
/// so no code generation / type adapters are needed.
class PlayerState {
  const PlayerState({
    this.coins = 0,
    this.wins = 0,
    this.bestCombo = 0,
    this.xp = 0,
    this.lessonStars = const {},
    this.lessonFails = const {},
    this.currentUnit = '',
    this.streak = 0,
    this.bestStreak = 0,
    this.lastActive = '',
    this.activity = const {},
    this.memes = const [],
    this.dailyDate = '',
    this.dailyWins = 0,
    this.dailyBestCombo = 0,
    this.dailyCoins = 0,
    this.dailyClaimed = false,
    this.sound = true,
    this.haptics = true,
    this.calmMode = false,
    this.voice = VoiceGender.female,
    this.autoSpeak = true,
    this.themeMode = ThemeMode.system,
    this.language = LanguagePref.system,
    this.skippedUpdateVersion = '',
  });

  final int coins;
  final int wins;
  final int bestCombo;
  final int xp;

  /// Best stars per completed lesson id (presence = completed).
  final Map<String, int> lessonStars;

  /// Failed attempts per lesson since its last win — softens the difficulty.
  final Map<String, int> lessonFails;

  /// The topic the "Продолжить" button resumes.
  final String currentUnit;

  final int streak;
  final int bestStreak;

  /// Date key of the last day with a won lesson.
  final String lastActive;

  /// XP per date key (last ~60 days) for the activity chart.
  final Map<String, int> activity;

  final List<String> memes;

  final String dailyDate;
  final int dailyWins;
  final int dailyBestCombo;
  final int dailyCoins;
  final bool dailyClaimed;

  final bool sound;
  final bool haptics;

  /// No countdown anywhere — the player learns at their own pace.
  final bool calmMode;

  /// Who reads the Armenian aloud.
  final VoiceGender voice;

  /// Read new words aloud as they appear.
  final bool autoSpeak;

  /// Light / dark look, or follow the phone.
  final ThemeMode themeMode;

  /// Interface and translation language, or follow the device.
  final LanguagePref language;

  /// GitHub release tag the player chose to skip.
  final String skippedUpdateVersion;

  int get completedLessons => lessonStars.length;
  int get totalStars => lessonStars.values.fold(0, (a, b) => a + b);
  bool isDone(String lessonId) => lessonStars.containsKey(lessonId);

  // XP levels: each level needs 100 more XP than the previous one.
  static int xpForLevel(int level) => 50 * level * (level - 1);
  int get level {
    var l = 1;
    while (xp >= xpForLevel(l + 1)) {
      l++;
    }
    return l;
  }

  double get levelProgress {
    final a = xpForLevel(level), b = xpForLevel(level + 1);
    return (xp - a) / (b - a);
  }

  /// The streak is alive if the player won something today or yesterday.
  int liveStreak(DateTime now) {
    final today = DailyChallenge.dateKey(now);
    final yesterday = DailyChallenge.dateKey(now.subtract(const Duration(days: 1)));
    return lastActive == today || lastActive == yesterday ? streak : 0;
  }

  Difficulty difficultyFor(String lessonId) =>
      Difficulty.forProgress(completedLessons: completedLessons, fails: lessonFails[lessonId] ?? 0, calm: calmMode);

  int dailyProgress(DailyChallenge c) => switch (c.goal) {
    DailyGoal.winGames => dailyWins,
    DailyGoal.reachCombo => dailyBestCombo,
    DailyGoal.earnCoins => dailyCoins,
  };

  PlayerState copyWith({
    int? coins,
    int? wins,
    int? bestCombo,
    int? xp,
    Map<String, int>? lessonStars,
    Map<String, int>? lessonFails,
    String? currentUnit,
    int? streak,
    int? bestStreak,
    String? lastActive,
    Map<String, int>? activity,
    List<String>? memes,
    String? dailyDate,
    int? dailyWins,
    int? dailyBestCombo,
    int? dailyCoins,
    bool? dailyClaimed,
    bool? sound,
    bool? haptics,
    bool? calmMode,
    VoiceGender? voice,
    bool? autoSpeak,
    ThemeMode? themeMode,
    LanguagePref? language,
    String? skippedUpdateVersion,
  }) => PlayerState(
    coins: coins ?? this.coins,
    wins: wins ?? this.wins,
    bestCombo: bestCombo ?? this.bestCombo,
    xp: xp ?? this.xp,
    lessonStars: lessonStars ?? this.lessonStars,
    lessonFails: lessonFails ?? this.lessonFails,
    currentUnit: currentUnit ?? this.currentUnit,
    streak: streak ?? this.streak,
    bestStreak: bestStreak ?? this.bestStreak,
    lastActive: lastActive ?? this.lastActive,
    activity: activity ?? this.activity,
    memes: memes ?? this.memes,
    dailyDate: dailyDate ?? this.dailyDate,
    dailyWins: dailyWins ?? this.dailyWins,
    dailyBestCombo: dailyBestCombo ?? this.dailyBestCombo,
    dailyCoins: dailyCoins ?? this.dailyCoins,
    dailyClaimed: dailyClaimed ?? this.dailyClaimed,
    sound: sound ?? this.sound,
    haptics: haptics ?? this.haptics,
    calmMode: calmMode ?? this.calmMode,
    voice: voice ?? this.voice,
    autoSpeak: autoSpeak ?? this.autoSpeak,
    themeMode: themeMode ?? this.themeMode,
    language: language ?? this.language,
    skippedUpdateVersion: skippedUpdateVersion ?? this.skippedUpdateVersion,
  );

  Map<String, dynamic> toMap() => {
    'coins': coins,
    'wins': wins,
    'bestCombo': bestCombo,
    'xp': xp,
    'lessonStars': lessonStars,
    'lessonFails': lessonFails,
    'currentUnit': currentUnit,
    'streak': streak,
    'bestStreak': bestStreak,
    'lastActive': lastActive,
    'activity': activity,
    'memes': memes,
    'dailyDate': dailyDate,
    'dailyWins': dailyWins,
    'dailyBestCombo': dailyBestCombo,
    'dailyCoins': dailyCoins,
    'dailyClaimed': dailyClaimed,
    'sound': sound,
    'haptics': haptics,
    'calmMode': calmMode,
    'voice': voice.name,
    'autoSpeak': autoSpeak,
    'themeMode': themeMode.name,
    'language': language.name,
    'skippedUpdateVersion': skippedUpdateVersion,
  };

  static Map<String, int> _intMap(Object? m) =>
      (m as Map?)?.map((k, v) => MapEntry(k as String, (v as num).toInt())) ?? const {};

  factory PlayerState.fromMap(Map<dynamic, dynamic>? m) {
    if (m == null) return const PlayerState();
    return PlayerState(
      coins: m['coins'] as int? ?? 0,
      wins: m['wins'] as int? ?? 0,
      bestCombo: m['bestCombo'] as int? ?? 0,
      xp: m['xp'] as int? ?? 0,
      lessonStars: _intMap(m['lessonStars']),
      lessonFails: _intMap(m['lessonFails']),
      currentUnit: m['currentUnit'] as String? ?? '',
      streak: m['streak'] as int? ?? 0,
      bestStreak: m['bestStreak'] as int? ?? 0,
      lastActive: m['lastActive'] as String? ?? '',
      activity: _intMap(m['activity']),
      memes: (m['memes'] as List?)?.cast<String>() ?? const [],
      dailyDate: m['dailyDate'] as String? ?? '',
      dailyWins: m['dailyWins'] as int? ?? 0,
      dailyBestCombo: m['dailyBestCombo'] as int? ?? 0,
      dailyCoins: m['dailyCoins'] as int? ?? 0,
      dailyClaimed: m['dailyClaimed'] as bool? ?? false,
      sound: m['sound'] as bool? ?? true,
      haptics: m['haptics'] as bool? ?? true,
      calmMode: m['calmMode'] as bool? ?? false,
      voice: VoiceGender.values.asNameMap()[m['voice']] ?? VoiceGender.female,
      autoSpeak: m['autoSpeak'] as bool? ?? true,
      themeMode: ThemeMode.values.asNameMap()[m['themeMode']] ?? ThemeMode.system,
      language: LanguagePref.values.asNameMap()[m['language']] ?? LanguagePref.system,
      skippedUpdateVersion: m['skippedUpdateVersion'] as String? ?? '',
    );
  }
}

/// What the player got for a finished mini-game — shown on the result card.
class RewardSummary {
  const RewardSummary({required this.coins, this.xp = 0, this.newMeme, this.dailyCompleted = false});

  final int coins;
  final int xp;
  final MemeCard? newMeme;
  final bool dailyCompleted;
}

final playerProvider = NotifierProvider<PlayerNotifier, PlayerState>(PlayerNotifier.new);

/// The device's preferred languages; the app keeps it current.
final deviceLocalesProvider = StateProvider<List<Locale>>((ref) => WidgetsBinding.instance.platformDispatcher.locales);

/// The language in effect. Also publishes it to [L10n] for code without a ref.
final langProvider = Provider<LearnerLang>((ref) {
  final pref = ref.watch(playerProvider.select((p) => p.language));
  return L10n.lang = pref.resolve(ref.watch(deviceLocalesProvider));
});

final dailyChallengeProvider = Provider<DailyChallenge>((ref) => DailyChallenge.forDate(DateTime.now()));

class PlayerNotifier extends Notifier<PlayerState> {
  /// Every N-th win drops a new meme sticker.
  static const memeEveryWins = 3;

  Box? get _box => Hive.isBoxOpen(kPlayerBox) ? Hive.box(kPlayerBox) : null;

  @override
  PlayerState build() {
    final loaded = PlayerState.fromMap(_box?.get('state') as Map?);
    _applySettings(loaded);
    return _rollDaily(loaded);
  }

  void _save(PlayerState s) {
    state = s;
    _box?.put('state', s.toMap());
  }

  PlayerState _rollDaily(PlayerState s) {
    final today = DailyChallenge.dateKey(DateTime.now());
    if (s.dailyDate == today) return s;
    return s.copyWith(dailyDate: today, dailyWins: 0, dailyBestCombo: 0, dailyCoins: 0, dailyClaimed: false);
  }

  /// Records a finished lesson and returns the rewards for the result card.
  ///
  /// First completion pays coins, XP and may drop a meme; replays and review
  /// lessons still give a little XP (practice counts) and keep the streak.
  RewardSummary recordLesson(GameResult r, {required Lesson lesson, required int baseReward, bool replay = false}) =>
      _record(r, id: lesson.id, review: lesson.kind == LessonKind.review, baseReward: baseReward, replay: replay);

  /// A finished Language Theatre play: stars and rewards under `theater.<play>`.
  RewardSummary recordTheater(String playId, GameResult r, {bool replay = false}) =>
      _record(r, id: theaterLessonId(playId), review: false, baseReward: 40, replay: replay);

  RewardSummary _record(GameResult r, {required String id, required bool review, required int baseReward, required bool replay}) {
    var s = _rollDaily(state);
    if (!r.won) {
      _save(s.copyWith(lessonFails: {...s.lessonFails, id: (s.lessonFails[id] ?? 0) + 1}));
      return const RewardSummary(coins: 0);
    }
    final daily = ref.read(dailyChallengeProvider);
    final wasDone = s.dailyProgress(daily) >= daily.target;
    final firstTime = !replay && !s.isDone(id) && !review;

    final coins = firstTime ? baseReward + r.score ~/ 10 + r.stars * 5 : 0;
    final xp = firstTime ? 20 + r.stars * 5 : 5 + r.stars * 2;
    final now = DateTime.now();
    final today = DailyChallenge.dateKey(now);
    final streak = s.lastActive == today ? s.streak : s.liveStreak(now) + 1;
    final activity = {...s.activity, today: (s.activity[today] ?? 0) + xp};
    if (activity.length > 60) {
      final keys = activity.keys.toList()..sort();
      for (final k in keys.take(activity.length - 60)) {
        activity.remove(k);
      }
    }

    final wins = s.wins + 1;
    s = s.copyWith(
      coins: s.coins + coins,
      wins: wins,
      xp: s.xp + xp,
      bestCombo: math.max(s.bestCombo, r.bestCombo),
      lessonStars: review ? null : {...s.lessonStars, id: math.max(s.lessonStars[id] ?? 0, r.stars)},
      lessonFails: {...s.lessonFails}..remove(id),
      streak: streak,
      bestStreak: math.max(s.bestStreak, streak),
      lastActive: today,
      activity: activity,
      dailyWins: s.dailyWins + 1,
      dailyBestCombo: math.max(s.dailyBestCombo, r.bestCombo),
      dailyCoins: s.dailyCoins + coins,
    );

    MemeCard? meme;
    if (firstTime && wins % memeEveryWins == 0) {
      meme = _pickLockedMeme(s, seed: wins);
      if (meme != null) s = s.copyWith(memes: [...s.memes, meme.id]);
    }
    _save(s);
    final nowDone = s.dailyProgress(daily) >= daily.target;
    return RewardSummary(coins: coins, xp: xp, newMeme: meme, dailyCompleted: !wasDone && nowDone);
  }

  /// A finished dictionary session: XP for the level and the weekly chart, and it keeps the streak alive.
  void recordPractice(int xp) {
    final s = _rollDaily(state);
    final now = DateTime.now();
    final today = DailyChallenge.dateKey(now);
    final streak = s.lastActive == today ? s.streak : s.liveStreak(now) + 1;
    _save(
      s.copyWith(
        xp: s.xp + xp,
        streak: streak,
        bestStreak: math.max(s.bestStreak, streak),
        lastActive: today,
        activity: {...s.activity, today: (s.activity[today] ?? 0) + xp},
      ),
    );
  }

  void selectUnit(String unitId) {
    if (state.currentUnit != unitId) _save(state.copyWith(currentUnit: unitId));
  }

  /// Claims the daily chest: coins + a guaranteed meme if any is left.
  RewardSummary? claimDaily() {
    final daily = ref.read(dailyChallengeProvider);
    var s = _rollDaily(state);
    if (s.dailyClaimed || s.dailyProgress(daily) < daily.target) return null;
    final meme = _pickLockedMeme(s, seed: DateTime.now().day);
    s = s.copyWith(
      coins: s.coins + daily.reward,
      dailyClaimed: true,
      memes: meme == null ? null : [...s.memes, meme.id],
    );
    _save(s);
    SfxService.instance.play(Sfx.coin);
    return RewardSummary(coins: daily.reward, newMeme: meme);
  }

  void toggleSound() {
    final s = state.copyWith(sound: !state.sound);
    _applySettings(s);
    _save(s);
  }

  void toggleHaptics() {
    final s = state.copyWith(haptics: !state.haptics);
    _applySettings(s);
    _save(s);
  }

  void toggleCalmMode() => _save(state.copyWith(calmMode: !state.calmMode));

  void setVoice(VoiceGender v) {
    final s = state.copyWith(voice: v);
    _applySettings(s);
    _save(s);
  }

  void toggleAutoSpeak() {
    final s = state.copyWith(autoSpeak: !state.autoSpeak);
    _applySettings(s);
    _save(s);
  }

  void setThemeMode(ThemeMode m) => _save(state.copyWith(themeMode: m));

  void setLanguage(LanguagePref l) => _save(state.copyWith(language: l));

  void setSkippedUpdateVersion(String tag) => _save(state.copyWith(skippedUpdateVersion: tag));

  /// Replaces everything with a backed-up state.
  void restore(PlayerState saved) {
    final s = saved.copyWith(skippedUpdateVersion: state.skippedUpdateVersion);
    _applySettings(s);
    _save(_rollDaily(s));
  }

  void resetProgress() {
    final s = PlayerState(
      sound: state.sound,
      haptics: state.haptics,
      calmMode: state.calmMode,
      voice: state.voice,
      autoSpeak: state.autoSpeak,
      themeMode: state.themeMode,
      language: state.language,
      skippedUpdateVersion: state.skippedUpdateVersion,
    );
    _save(_rollDaily(s));
  }

  MemeCard? _pickLockedMeme(PlayerState s, {required int seed}) {
    final locked = memeCatalog.where((m) => !s.memes.contains(m.id)).toList();
    if (locked.isEmpty) return null;
    return locked[math.Random(seed).nextInt(locked.length)];
  }

  void _applySettings(PlayerState s) {
    SfxService.instance
      ..soundOn = s.sound
      ..hapticsOn = s.haptics;
    VoiceService.instance
      ..gender = s.voice
      ..autoPlay = s.autoSpeak;
  }
}

// ---------------------------------------------------------------------------
// Progress queries over the course.
// ---------------------------------------------------------------------------

extension CourseProgress on PlayerState {
  bool sectionUnlocked(CourseSection s) => completedLessons >= s.unlockAt;

  int unitDone(CourseUnit u) => u.lessons.where((l) => isDone(l.id)).length;

  double unitProgress(CourseUnit u) => u.lessons.isEmpty ? 0 : unitDone(u) / u.lessons.length;

  int unitStars(CourseUnit u) => u.lessons.fold(0, (a, l) => a + (lessonStars[l.id] ?? 0));

  /// Lessons open in order inside a unit.
  bool lessonAvailable(Lesson l) => l.index == 0 || isDone(l.unit.lessons[l.index - 1].id);

  /// First lesson not yet passed, or null when the unit is complete.
  Lesson? nextLesson(CourseUnit u) {
    for (final l in u.lessons) {
      if (!isDone(l.id)) return l;
    }
    return null;
  }

  /// The unit "Продолжить" leads to: the chosen one, else the first unfinished.
  CourseUnit currentUnitIn(Course c) {
    final chosen = c.unit(currentUnit);
    if (chosen != null && sectionUnlocked(chosen.section)) return chosen;
    for (final u in c.units) {
      if (sectionUnlocked(u.section) && nextLesson(u) != null) return u;
    }
    return c.units.first;
  }

  /// Distinct Armenian items taught by completed lessons, per skill.
  Set<String> learnedItems(Course c, {bool letters = false}) => {
    for (final u in c.units)
      for (final l in u.lessons)
        if (isDone(l.id) && (l.kind == LessonKind.letters) == letters) ...l.teaches,
  };

  /// 0..1 completion of all units training [skill].
  double skillProgress(Course c, Skill skill) {
    var total = 0, done = 0;
    for (final u in c.units.where((u) => u.skill == skill)) {
      total += u.lessons.length;
      done += unitDone(u);
    }
    return total == 0 ? 0 : done / total;
  }
}
