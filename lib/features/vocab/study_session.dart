import 'dart:math' as math;

import '../../core/audio/voice.dart';
import '../../course/course.dart';
import '../../data/armenian_alphabet.dart';
import 'srs.dart';
import 'vocab_state.dart';
import '../../core/l10n/l10n.dart';

/// How a study session drills the words.
enum StudyMode {
  smart(L('Умная', 'Smart'), L('Упражнения растут вместе со словом: узнать, вспомнить, написать', 'Exercises grow with each word: recognise, recall, spell')),
  cards(L('Карточки', 'Flashcards'), L('Вспомни перевод и честно оцени себя', 'Recall the translation and grade yourself honestly')),
  quiz(L('Тест', 'Quiz'), L('Выбери верный вариант из четырёх', 'Pick the right one of four')),
  build(L('Сборка', 'Spelling'), L('Собери армянское слово из букв', 'Build the Armenian word from letters')),
  listen(L('На слух', 'By ear'), L('Слушай армянское слово и выбирай перевод', 'Listen to the Armenian word and pick the translation'));

  const StudyMode(this._label, this._hint);

  final L _label;
  String get label => _label.text;
  final L _hint;
  String get hint => _hint.text;
}

enum ExerciseKind {
  /// First exposure to a new word: big picture, word, translation. Not graded.
  intro,

  /// Flashcard: recall, flip, grade yourself.
  flip,

  /// Armenian word → pick the translation.
  choice,

  /// Armenian word → pick its picture.
  picture,

  /// Translation (+ picture) → pick the Armenian word.
  reverse,

  /// Translation (+ picture) → assemble the Armenian word from letter tiles.
  build,

  /// The Armenian word is only heard → pick the translation.
  listen,
}

class Exercise {
  Exercise(
    this.item,
    this.kind, {
    this.options = const [],
    this.reversed = false,
    this.tiles = const [],
    this.retry = false,
  });

  final VocabItem item;
  final ExerciseKind kind;

  /// Answer options (the right one is [item]), shuffled.
  final List<VocabItem> options;

  /// Flashcards: the question side is Russian, the answer Armenian.
  final bool reversed;

  /// Build: shuffled letter tiles (the word's letters + a few extra).
  final List<String> tiles;

  /// A second try after a mistake in this session.
  final bool retry;

  bool get graded => kind != ExerciseKind.intro;

  /// Build: the letters in the right order.
  List<String> get answer => graphemes(item.hy);
}

/// Splits Armenian text into tiles: "ու" is one letter.
List<String> graphemes(String word) {
  final out = <String>[];
  final chars = word.split('');
  for (var i = 0; i < chars.length; i++) {
    final c = chars[i];
    if ((c == 'ո' || c == 'Ո') && i + 1 < chars.length && chars[i + 1] == 'ւ') {
      out.add('$cւ');
      i++;
    } else {
      out.add(c);
    }
  }
  return out;
}

bool _isArmenianLetter(String g) => g.runes.every((r) => r >= 0x0531 && r <= 0x0587);

/// A word short and plain enough to assemble from tiles.
bool canBuild(VocabItem w) {
  final g = graphemes(w.hy);
  return g.length >= 2 && g.length <= 9 && g.every(_isArmenianLetter);
}

/// One sitting: a queue of exercises over due reviews and a few new words.
///
/// The methods behind it:
/// * **spaced repetition** — only words that are due (see [Srs]) plus a daily
///   dose of new ones;
/// * **small chunks** — new words come in threes: see them, then test them
///   right away, then a few reviews before the next three;
/// * **active recall, from easy to hard** — recognising (picture, choice),
///   recalling (reverse, flashcard), producing (assemble the word);
/// * **interleaving** — reviews and new words are mixed, not blocked by topic;
/// * **relearning** — a miss returns a few cards later as an easier exercise.
class StudySession {
  StudySession._(
    this.queue,
    this.newWords,
    this.practice,
    this._random,
    this._pool,
    this._deck,
    this.mode,
    this.direction,
  );

  /// [items] is the deck; [pool] the distractor reserve (all known words).
  factory StudySession.plan({
    required List<VocabItem> items,
    required Map<String, CardProgress> progress,
    required List<VocabItem> pool,
    required DateTime now,
    StudyMode mode = StudyMode.smart,
    CardDirection direction = CardDirection.mix,
    int newLimit = 10,
    int size = 15,
    bool practice = false,
    math.Random? random,
  }) {
    final rnd = random ?? math.Random();
    var reviews = <VocabItem>[];
    var fresh = <VocabItem>[];
    if (!practice) {
      reviews =
          items.where((w) => progress[w.hy]?.isDue(now) ?? false).toList()
            ..sort((a, b) => progress[a.hy]!.due.compareTo(progress[b.hy]!.due));
      reviews = reviews.take(size).toList();
      fresh =
          items
              .where((w) => !progress.containsKey(w.hy))
              .take(math.min(newLimit, math.max(0, size - reviews.length)))
              .toList();
    } else {
      // Drill: the weakest words first, whether due or not.
      final known = items.where((w) => progress.containsKey(w.hy)).toList()..shuffle(rnd);
      known.sort((a, b) => progress[a.hy]!.mastery.compareTo(progress[b.hy]!.mastery));
      reviews = known.take(size).toList();
    }
    reviews.shuffle(rnd);

    final s = StudySession._([], {for (final w in fresh) w.hy}, practice, rnd, pool, items, mode, direction);
    var r = 0;
    for (var i = 0; i < fresh.length; i += 3) {
      final chunk = fresh.sublist(i, math.min(i + 3, fresh.length));
      s.queue.addAll([for (final w in chunk) Exercise(w, ExerciseKind.intro)]);
      s.queue.addAll([for (final w in chunk) s._exercise(w, null)]..shuffle(rnd));
      for (final w in reviews.skip(r).take(3)) {
        s.queue.add(s._exercise(w, progress[w.hy]));
      }
      r += 3;
    }
    for (final w in reviews.skip(r)) {
      s.queue.add(s._exercise(w, progress[w.hy]));
    }
    return s;
  }

  final List<Exercise> queue;

  /// Words seen for the first time in this session.
  final Set<String> newWords;

  /// Drilling not-yet-due words (right answers keep their schedule).
  final bool practice;
  final StudyMode mode;
  final CardDirection direction;
  final math.Random _random;
  final List<VocabItem> _pool;
  final List<VocabItem> _deck;

  int pos = 0;

  /// First graded answer per word: true = right on the first try.
  final Map<String, bool> firstTry = {};

  /// Mistakes, retries included.
  int mistakes = 0;

  Exercise? get current => pos < queue.length ? queue[pos] : null;
  bool get isEmpty => queue.isEmpty;
  bool get isDone => pos >= queue.length;
  int get correctFirst => firstTry.values.where((v) => v).length;

  /// 0..1 share of words answered right on the first try.
  double get accuracy => firstTry.isEmpty ? 1 : correctFirst / firstTry.length;

  /// Records an answer to the current exercise and moves on. A miss brings
  /// the word back three cards later, as an easier recognition task.
  void answer(bool correct) {
    final ex = current;
    if (ex == null) return;
    if (ex.graded) {
      firstTry.putIfAbsent(ex.item.hy, () => correct);
      if (!correct) {
        mistakes++;
        final retry = _exercise(ex.item, null, retry: true);
        queue.insert(math.min(pos + 4, queue.length), retry);
      }
    }
    pos++;
  }

  /// "Уже знаю" on an intro card: the word skips its drills.
  void skipKnown() {
    final ex = current;
    if (ex == null) return;
    firstTry[ex.item.hy] = true;
    newWords.remove(ex.item.hy);
    for (var i = queue.length - 1; i > pos; i--) {
      if (queue[i].item.hy == ex.item.hy) queue.removeAt(i);
    }
    pos++;
  }

  Exercise _exercise(VocabItem w, CardProgress? p, {bool retry = false}) {
    final strength = p?.strength ?? Strength.fresh;
    final early = retry || strength.index <= Strength.learning.index;
    // Recall the translation first; producing the Armenian word comes once it is familiar.
    final flipBack = switch (direction) {
      CardDirection.hy => false,
      CardDirection.ru => true,
      CardDirection.mix =>
        mode == StudyMode.smart ? strength.index >= Strength.learned.index : !early && _random.nextBool(),
    };

    ExerciseKind recognise() =>
        _pictureOptions(w) != null && _random.nextInt(3) > 0 ? ExerciseKind.picture : ExerciseKind.choice;
    // Listening needs the recording; custom words have none.
    final audible = VoiceService.instance.has(w.hy);

    final kind =
        retry
            ? recognise()
            : switch (mode) {
              StudyMode.cards => ExerciseKind.flip,
              StudyMode.quiz => early ? recognise() : (_random.nextBool() ? ExerciseKind.reverse : recognise()),
              StudyMode.build => canBuild(w) ? ExerciseKind.build : ExerciseKind.reverse,
              StudyMode.listen => audible ? ExerciseKind.listen : ExerciseKind.choice,
              StudyMode.smart => switch (strength) {
                Strength.fresh || Strength.learning => recognise(),
                Strength.familiar => switch (_random.nextInt(audible ? 3 : 2)) {
                  0 => ExerciseKind.reverse,
                  1 => ExerciseKind.flip,
                  _ => ExerciseKind.listen,
                },
                _ => canBuild(w) && _random.nextBool() ? ExerciseKind.build : ExerciseKind.flip,
              },
            };

    return switch (kind) {
      ExerciseKind.picture => Exercise(w, kind, options: _pictureOptions(w)!, retry: retry),
      ExerciseKind.choice ||
      ExerciseKind.reverse ||
      ExerciseKind.listen => Exercise(w, kind, options: _options(w), retry: retry),
      ExerciseKind.build => Exercise(w, kind, tiles: _tiles(w), retry: retry),
      ExerciseKind.flip => Exercise(w, kind, reversed: flipBack, retry: retry),
      ExerciseKind.intro => Exercise(w, kind),
    };
  }

  /// Three distractors: from the same deck first (harder, more useful), then the whole course.
  /// Phrases compete with phrases, single words with words.
  List<VocabItem> _options(VocabItem w, {bool Function(VocabItem)? where}) {
    final phrase = w.hy.contains(' ');
    bool ok(VocabItem o) => o.hy != w.hy && o.ru != w.ru && o.hy.contains(' ') == phrase && (where?.call(o) ?? true);
    final picked = <VocabItem>[];
    for (final source in [_deck, _pool]) {
      final c = source.where(ok).toList()..shuffle(_random);
      for (final o in c) {
        if (picked.length >= 3) break;
        if (picked.every((p) => p.ru != o.ru && p.hy != o.hy && (where == null || p.emoji != o.emoji))) picked.add(o);
      }
    }
    return [w, ...picked]..shuffle(_random);
  }

  List<VocabItem>? _pictureOptions(VocabItem w) {
    if (w.emoji == null) return null;
    final o = _options(w, where: (o) => o.emoji != null && o.emoji != w.emoji);
    return o.length == 4 ? o : null;
  }

  List<String> _tiles(VocabItem w) {
    final g = graphemes(w.hy);
    final extra = armenianAlphabet.map((l) => l.lower).where((l) => !g.contains(l)).toList()..shuffle(_random);
    return [...g, ...extra.take(g.length <= 4 ? 2 : 3)]..shuffle(_random);
  }
}
