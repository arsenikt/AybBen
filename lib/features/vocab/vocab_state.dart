import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../course/course.dart';
import '../../theater/play.dart';
import '../meta/daily_challenge.dart';
import 'srs.dart';
import '../../core/l10n/l10n.dart';

const kVocabBox = 'vocab';

/// A dictionary the player made: any course words plus their own ones.
class UserDeck {
  const UserDeck({required this.id, required this.title, this.emoji = '📒', this.items = const []});

  final String id;
  final String title;
  final String emoji;
  final List<VocabItem> items;

  bool contains(String hy) => items.any((w) => w.hy == hy);

  UserDeck copyWith({String? title, String? emoji, List<VocabItem>? items}) =>
      UserDeck(id: id, title: title ?? this.title, emoji: emoji ?? this.emoji, items: items ?? this.items);

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'emoji': emoji,
    'items': [for (final w in items) w.toJson()],
  };

  factory UserDeck.fromMap(Map<dynamic, dynamic> m) => UserDeck(
    id: m['id'] as String,
    title: m['title'] as String,
    emoji: m['emoji'] as String? ?? '📒',
    items: [
      for (final w in (m['items'] as List? ?? const []).cast<Map<dynamic, dynamic>>())
        VocabItem.fromJson(w.cast<String, dynamic>()),
    ],
  );
}

/// Which side of a flashcard is the question.
enum CardDirection {
  hy(L('Армянский → русский', 'Armenian → English')),
  ru(L('Русский → армянский', 'English → Armenian')),
  mix(L('Вперемешку', 'Mixed'));

  const CardDirection(this._label);

  final L _label;
  String get label => _label.text;
}

/// Everything the dictionary remembers. Stored as a plain map in Hive (box [kVocabBox]).
class VocabState {
  const VocabState({
    this.cards = const {},
    this.decks = const [],
    this.favorites = const {},
    this.dailyNew = 10,
    this.sessionSize = 15,
    this.direction = CardDirection.mix,
    this.dayKey = '',
    this.newToday = 0,
    this.reviewsToday = 0,
  });

  /// Review state by Armenian word. No entry = a word never studied.
  final Map<String, CardProgress> cards;
  final List<UserDeck> decks;
  final Set<String> favorites;

  /// New words per day — the main knob against overload.
  final int dailyNew;

  /// Cards in one study session.
  final int sessionSize;
  final CardDirection direction;

  final String dayKey;
  final int newToday;
  final int reviewsToday;

  int newLeft(DateTime now) => dayKey == DailyChallenge.dateKey(now) ? math.max(0, dailyNew - newToday) : dailyNew;

  int newTodayAt(DateTime now) => dayKey == DailyChallenge.dateKey(now) ? newToday : 0;

  int reviewsTodayAt(DateTime now) => dayKey == DailyChallenge.dateKey(now) ? reviewsToday : 0;

  UserDeck? deck(String id) {
    for (final d in decks) {
      if (d.id == id) return d;
    }
    return null;
  }

  VocabState copyWith({
    Map<String, CardProgress>? cards,
    List<UserDeck>? decks,
    Set<String>? favorites,
    int? dailyNew,
    int? sessionSize,
    CardDirection? direction,
    String? dayKey,
    int? newToday,
    int? reviewsToday,
  }) => VocabState(
    cards: cards ?? this.cards,
    decks: decks ?? this.decks,
    favorites: favorites ?? this.favorites,
    dailyNew: dailyNew ?? this.dailyNew,
    sessionSize: sessionSize ?? this.sessionSize,
    direction: direction ?? this.direction,
    dayKey: dayKey ?? this.dayKey,
    newToday: newToday ?? this.newToday,
    reviewsToday: reviewsToday ?? this.reviewsToday,
  );

  Map<String, dynamic> toMap() => {
    'cards': {for (final e in cards.entries) e.key: e.value.toMap()},
    'decks': [for (final d in decks) d.toMap()],
    'favorites': favorites.toList(),
    'dailyNew': dailyNew,
    'sessionSize': sessionSize,
    'direction': direction.name,
    'dayKey': dayKey,
    'newToday': newToday,
    'reviewsToday': reviewsToday,
  };

  factory VocabState.fromMap(Map<dynamic, dynamic>? m) {
    if (m == null) return const VocabState();
    return VocabState(
      cards: {
        for (final e in (m['cards'] as Map? ?? const {}).entries) e.key as String: CardProgress.fromMap(e.value as Map),
      },
      decks: [for (final d in (m['decks'] as List? ?? const []).cast<Map<dynamic, dynamic>>()) UserDeck.fromMap(d)],
      favorites: {...(m['favorites'] as List? ?? const []).cast<String>()},
      dailyNew: m['dailyNew'] as int? ?? 10,
      sessionSize: m['sessionSize'] as int? ?? 15,
      direction: CardDirection.values.asNameMap()[m['direction']] ?? CardDirection.mix,
      dayKey: m['dayKey'] as String? ?? '',
      newToday: m['newToday'] as int? ?? 0,
      reviewsToday: m['reviewsToday'] as int? ?? 0,
    );
  }
}

final vocabProvider = NotifierProvider<VocabNotifier, VocabState>(VocabNotifier.new);

class VocabNotifier extends Notifier<VocabState> {
  Box? get _box => Hive.isBoxOpen(kVocabBox) ? Hive.box(kVocabBox) : null;

  @override
  VocabState build() => VocabState.fromMap(_box?.get('state') as Map?);

  void _save(VocabState s) {
    state = s;
    _box?.put('state', s.toMap());
  }

  VocabState _rollDay(VocabState s, DateTime now) {
    final today = DailyChallenge.dateKey(now);
    return s.dayKey == today ? s : s.copyWith(dayKey: today, newToday: 0, reviewsToday: 0);
  }

  /// Grades one answer and reschedules the word.
  ///
  /// In [practice] (drilling words that are not due yet) a right answer keeps the
  /// schedule as is — cramming must not push reviews further away — while a
  /// wrong one still sends the word back to relearning.
  CardProgress review(VocabItem item, Grade grade, {DateTime? now, bool practice = false}) {
    now ??= DateTime.now();
    var s = _rollDay(state, now);
    final old = s.cards[item.hy];
    if (practice && old != null && !old.isDue(now) && grade != Grade.again) {
      _save(s.copyWith(reviewsToday: s.reviewsToday + 1));
      return old;
    }
    final next = Srs.review(old, grade, now);
    s = s.copyWith(
      cards: {...s.cards, item.hy: next},
      newToday: s.newToday + (old == null ? 1 : 0),
      reviewsToday: s.reviewsToday + 1,
    );
    _save(s);
    return next;
  }

  /// Words passed in course lessons join the review queue (due tomorrow) — the
  /// lesson was the first exposure, the dictionary takes care of retention.
  int importLearned(Iterable<String> words, {DateTime? now}) {
    now ??= DateTime.now();
    final add = {
      for (final hy in words)
        if (!state.cards.containsKey(hy))
          hy: CardProgress(interval: 1, due: now.add(const Duration(days: 1)), reps: 1, streak: 1),
    };
    if (add.isNotEmpty) _save(state.copyWith(cards: {...state.cards, ...add}));
    return add.length;
  }

  void toggleFavorite(String hy) {
    final f = {...state.favorites};
    if (!f.remove(hy)) f.add(hy);
    _save(state.copyWith(favorites: f));
  }

  /// Creates an empty user dictionary and returns its id.
  String createDeck(String title, {String emoji = '📒', List<VocabItem> items = const []}) {
    final id = 'my${DateTime.now().microsecondsSinceEpoch}';
    _save(state.copyWith(decks: [...state.decks, UserDeck(id: id, title: title, emoji: emoji, items: items)]));
    return id;
  }

  void editDeck(String id, {String? title, String? emoji}) =>
      _updateDeck(id, (d) => d.copyWith(title: title, emoji: emoji));

  void deleteDeck(String id) => _save(state.copyWith(decks: state.decks.where((d) => d.id != id).toList()));

  /// Adds [item] (or replaces a word with the same Armenian spelling).
  void addToDeck(String id, VocabItem item) =>
      _updateDeck(id, (d) => d.copyWith(items: [...d.items.where((w) => w.hy != item.hy), item]));

  void removeFromDeck(String id, String hy) =>
      _updateDeck(id, (d) => d.copyWith(items: d.items.where((w) => w.hy != hy).toList()));

  void _updateDeck(String id, UserDeck Function(UserDeck) f) =>
      _save(state.copyWith(decks: [for (final d in state.decks) d.id == id ? f(d) : d]));

  void setDailyNew(int n) => _save(state.copyWith(dailyNew: n));

  void setSessionSize(int n) => _save(state.copyWith(sessionSize: n));

  void setDirection(CardDirection d) => _save(state.copyWith(direction: d));

  /// Replaces everything with a backed-up state.
  void restore(VocabState saved) => _save(saved);

  /// Forgets all review history; user dictionaries and settings stay.
  void resetProgress() => _save(
    VocabState(
      decks: state.decks,
      favorites: state.favorites,
      dailyNew: state.dailyNew,
      sessionSize: state.sessionSize,
      direction: state.direction,
    ),
  );
}

// ---------------------------------------------------------------------------
// Decks: what the player can study.
// ---------------------------------------------------------------------------

enum DeckKind { topic, user, smart }

class Deck {
  const Deck({
    required this.id,
    required this.title,
    required this.kind,
    required this.items,
    this.subtitle = '',
    this.emoji = '📘',
    this.icon,
    this.unit,
  });

  /// `u:<unit>` for topics, `my…` for user dictionaries, `@due` / `@fav` / `@hard` / `@all` for smart ones.
  final String id;
  final String title;
  final String subtitle;
  final DeckKind kind;
  final List<VocabItem> items;
  final String emoji;

  /// Art icon in assets/icons ([emoji] is the fallback).
  final String? icon;
  final CourseUnit? unit;

  bool get editable => kind == DeckKind.user;
}

/// Summary of a deck for its progress ring and badges.
class DeckStats {
  DeckStats(Deck deck, VocabState s, DateTime now) {
    for (final w in deck.items) {
      final p = s.cards[w.hy];
      if (p == null) {
        fresh++;
        continue;
      }
      if (p.isDue(now)) due++;
      if (p.strength.index >= Strength.learned.index) learned++;
      mastery += p.mastery;
    }
    total = deck.items.length;
    if (total > 0) mastery /= total;
  }

  int total = 0;
  int fresh = 0;
  int due = 0;
  int learned = 0;

  /// Average 0..1 mastery (new words count as 0).
  double mastery = 0;

  int get started => total - fresh;
}

/// The course's words + the player's dictionaries, as study decks.
class VocabLibrary {
  VocabLibrary(this.course, this.state);

  final Course course;
  final VocabState state;

  static const dueId = '@due', favId = '@fav', hardId = '@hard', allId = '@all';

  late final List<Deck> topicDecks = [
    for (final u in course.units)
      if (u.words.isNotEmpty || u.phrases.isNotEmpty)
        Deck(
          id: 'u:${u.id}',
          title: u.title,
          subtitle: u.section.title,
          kind: DeckKind.topic,
          items: _unique([...u.words, ...u.phrases]),
          emoji: u.emoji,
          icon: u.letters.isEmpty ? u.icon : null,
          unit: u,
        ),
  ];

  late final List<Deck> userDecks = [
    for (final d in state.decks)
      Deck(id: d.id, title: d.title, kind: DeckKind.user, items: [for (final w in d.items) _current(w)], emoji: d.emoji),
  ];

  late final Map<String, List<VocabItem>> _courseWords = () {
    final out = <String, List<VocabItem>>{};
    for (final w in [...course.allWords, ...course.allPhrases, ...theaterWords]) {
      (out[w.hy] ??= []).add(w);
    }
    return out;
  }();

  /// A course word saved in a dictionary keeps the translation it was added
  /// with; after a language switch show the course's current one. The player's
  /// own translations stay as typed.
  VocabItem _current(VocabItem saved) {
    for (final w in _courseWords[saved.hy] ?? const <VocabItem>[]) {
      if (saved.ru == w.ru || saved.ru == w.alt) return w;
    }
    return saved;
  }

  /// Words met in the Language Theatre: they are reviewed like course words.
  late final List<VocabItem> theaterWords = TheaterData.instance?.vocab ?? const [];

  /// Every known word by its Armenian spelling (course first, then the theatre, then the player's own words).
  late final Map<String, VocabItem> index = {
    for (final d in userDecks.reversed)
      for (final w in d.items) w.hy: w,
    for (final w in theaterWords) w.hy: w,
    for (final w in course.allWords) w.hy: w,
    for (final w in course.allPhrases) w.hy: w,
  };

  /// Distractor pool for quizzes: single words first (phrases make poor options for words).
  late final List<VocabItem> allItems = _unique([
    ...course.allWords,
    ...course.allPhrases,
    ...theaterWords,
    for (final d in userDecks) ...d.items,
  ]);

  /// The topic that teaches [hy], if any.
  late final Map<String, Deck> _topicOf = {
    for (final d in topicDecks.reversed)
      for (final w in d.items) w.hy: d,
  };
  Deck? topicOf(String hy) => _topicOf[hy];

  List<VocabItem> _studied(bool Function(String hy, CardProgress p) test) => [
    for (final e in state.cards.entries)
      if (test(e.key, e.value) && index[e.key] != null) index[e.key]!,
  ];

  List<VocabItem> dueItems(DateTime now) {
    final items = _studied((_, p) => p.isDue(now))
      ..sort((a, b) => state.cards[a.hy]!.due.compareTo(state.cards[b.hy]!.due));
    return items;
  }

  List<Deck> smartDecks(DateTime now) => [
    Deck(
      id: dueId,
      title: tr('К повторению', 'To review'),
      subtitle: tr('Пора освежить в памяти', 'Time to refresh your memory'),
      kind: DeckKind.smart,
      items: dueItems(now),
      emoji: '🔁',
      icon: 'ico_review',
    ),
    Deck(
      id: favId,
      title: tr('Избранное', 'Favourites'),
      subtitle: tr('Слова со звёздочкой', 'Starred words'),
      kind: DeckKind.smart,
      items: [
        for (final hy in state.favorites)
          if (index[hy] != null) index[hy]!,
      ],
      emoji: '⭐',
      icon: 'ico_star',
    ),
    Deck(
      id: hardId,
      title: tr('Трудные слова', 'Hard words'),
      subtitle: tr('Часто забываются — учим чаще', 'Often forgotten, practised more'),
      kind: DeckKind.smart,
      items: _studied((_, p) => p.isHard),
      emoji: '🧠',
      icon: 'ico_bolt',
    ),
    Deck(
      id: allId,
      title: tr('Все мои слова', 'All my words'),
      subtitle: tr('Всё, что уже в повторении', 'Everything already in review'),
      kind: DeckKind.smart,
      items: _studied((_, _) => true),
      emoji: '📚',
      icon: 'ico_books',
    ),
  ];

  Deck? deck(String id, DateTime now) {
    for (final d in [...topicDecks, ...userDecks, ...smartDecks(now)]) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Search by Armenian, transliteration or translation.
  List<VocabItem> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return [
      for (final w in index.values)
        if (w.hy.toLowerCase().contains(q) || w.tr.toLowerCase().contains(q) || w.ru.toLowerCase().contains(q)) w,
    ];
  }

  static List<VocabItem> _unique(List<VocabItem> items) {
    final seen = <String>{};
    return [
      for (final w in items)
        if (seen.add(w.hy)) w,
    ];
  }
}

final vocabLibraryProvider = Provider<VocabLibrary?>((ref) {
  final course = ref.watch(courseProvider).valueOrNull;
  if (course == null) return null;
  return VocabLibrary(course, ref.watch(vocabProvider));
});
