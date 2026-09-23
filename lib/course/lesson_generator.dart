import 'dart:math' as math;

import '../data/armenian_alphabet.dart';
import '../engine/mini_game_level.dart';
import '../engine/mini_game_registry.dart';
import 'course.dart';

/// Kinds of lessons a unit can contain, in the order they usually appear.
enum LessonKind {
  letters('Знакомство с буквами', '🔤', 'Смотри на букву, запоминай имя и звук.'),
  sound('Звуки букв', '🔊', 'Буква и звук совпадают? Вправо — да, влево — нет.'),
  name('Имена букв', '🏷', 'Имя буквы подходит? Вправо — да, влево — нет.'),
  letterPairs('Пары букв', '🧩', 'Соедини букву с её звуком.'),
  mixed('Буквенный микс', '🌀', 'Звук, имя или латиница — всё вперемешку.'),
  read('Читаем слова', '👀', 'Прочитай слово и выбери, как оно звучит.'),
  learn('Новые слова', '📖', 'Посмотри карточки и запомни. Таймера нет!'),
  quizRu('Что это значит?', '❓', 'Выбери правильный перевод.'),
  pairs('Пары', '🧩', 'Соедини армянское слово с переводом.'),
  quizHy('Как сказать?', '💬', 'Выбери, как это будет по-армянски.'),
  phrases('Фразы', '🗣', 'Живые фразы на каждый день. Запоминай!'),
  swipe('Свайп-перевод', '👆', 'Перевод верный? Вправо — да, влево — нет.'),
  spell('Собери слово', '⚔️', 'Собирай слово по буквам, пока враг не дошёл до стены.'),
  gaps('Вставь слово', '✏️', 'Выбери слово, которое подходит в пропуск.'),
  build('Собери фразу', '🧱', 'Расставь армянские слова в правильном порядке.'),
  scene('Сценка', '🎭', ''),
  boss('Итоговый тест', '🏆', 'Всё, что было в теме. Покажи, чему научился!'),
  review('Повторение', '🔁', 'Повторяем пройденное — так слова остаются в памяти.');

  const LessonKind(this.title, this.emoji, this.howTo);

  final String title;
  final String emoji;
  final String howTo;

  /// Art icon in assets/icons/ ([emoji] is the fallback).
  // `this.` matters: the bare `name` would resolve to the enum value LessonKind.name.
  String get icon => 'ico_k_${this.name}';
}

/// What the generator needs to know at play time.
class LessonContext {
  const LessonContext({this.seed = 0, this.hints = true});

  /// Varies which questions are asked and in what order.
  final int seed;

  /// Show transliteration next to Armenian (beginners).
  final bool hints;
}

class Lesson {
  Lesson({
    required this.id,
    required this.unit,
    required this.index,
    required this.kind,
    required this.title,
    required Map<String, dynamic> Function(LessonContext ctx) builder,
    this.teaches = const [],
  }) : _builder = builder;

  /// Stable across content edits as long as the kind stays: `food.pairs`.
  final String id;
  final CourseUnit unit;

  /// Position inside the unit (review lessons: -1).
  final int index;
  final LessonKind kind;
  final String title;

  /// Armenian items this lesson introduces — counted as "learned" once won.
  final List<String> teaches;
  final Map<String, dynamic> Function(LessonContext ctx) _builder;

  Map<String, dynamic> json(LessonContext ctx) => _builder(ctx);

  MiniGameLevel build(LessonContext ctx) => MiniGameRegistry.parseLevel(json(ctx));
}

/// Turns a unit's raw material into a sequence of lessons.
class LessonGenerator {
  LessonGenerator(this.course);

  final Course course;

  static const chunk = 8;

  List<Lesson> lessonsFor(CourseUnit u) {
    final out = <Lesson>[];
    void add(
      LessonKind kind,
      Map<String, dynamic> Function(LessonContext) b, {
      String? suffix,
      String? title,
      List<String> teaches = const [],
    }) {
      out.add(
        Lesson(
          id: '${u.id}.${kind.name}${suffix ?? ''}',
          unit: u,
          index: out.length,
          kind: kind,
          title: title ?? kind.title,
          builder: b,
          teaches: teaches,
        ),
      );
    }

    if (u.letters.isNotEmpty) {
      add(LessonKind.letters, (c) => _letters(u, c), teaches: u.letters);
      add(LessonKind.sound, (c) => _tinderLetters(u, c, 'sound'));
      add(LessonKind.letterPairs, (c) => _letterPairs(u, c));
      add(LessonKind.name, (c) => _tinderLetters(u, c, 'name'));
      if (u.words.length >= 3) add(LessonKind.read, (c) => _read(u, c), teaches: [for (final w in u.words) w.hy]);
      add(LessonKind.mixed, (c) => _tinderLetters(u, c, 'mixed'));
      if (_spellable(u.words).length >= 3) add(LessonKind.spell, (c) => _spell(u, c));
      add(LessonKind.boss, (c) => _boss(u, c));
      return out;
    }

    final chunks = [
      for (var i = 0; i < u.words.length; i += chunk) u.words.sublist(i, math.min(i + chunk, u.words.length)),
    ];
    for (var i = 0; i < chunks.length; i++) {
      final part = chunks[i];
      final n = chunks.length > 1 ? ' ${i + 1}' : '';
      add(
        LessonKind.learn,
        (c) => _learn(u, c, part, withNotes: i == 0),
        suffix: i == 0 ? '' : '${i + 1}',
        title: '${LessonKind.learn.title}$n',
        teaches: [for (final w in part) w.hy],
      );
      add(
        LessonKind.quizRu,
        (c) => _quizRu(u, c, part, count: 6),
        suffix: i == 0 ? '' : '${i + 1}',
        title: '${LessonKind.quizRu.title}$n',
      );
    }
    if (u.words.length >= 4) add(LessonKind.pairs, (c) => _pairs(u, c));
    if (u.words.length >= 3) add(LessonKind.quizHy, (c) => _quizHy(u, c));
    if (u.phrases.length >= 2) {
      add(LessonKind.phrases, (c) => _learnPhrases(u, c), teaches: [for (final p in u.phrases) p.hy]);
    }
    if (u.words.length + u.phrases.length >= 4) add(LessonKind.swipe, (c) => _swipe(u, c));
    if (_spellable(u.words).length >= 3) add(LessonKind.spell, (c) => _spell(u, c));
    if (u.gaps.length >= 3) add(LessonKind.gaps, (c) => _gaps(u, c));
    if (u.sentences.length >= 2) add(LessonKind.build, (c) => _build(u, c));
    for (final s in u.scenes) {
      final scene = course.scenes[s];
      if (scene == null) continue;
      add(LessonKind.scene, (c) => {...scene}, suffix: '_$s', title: scene['title'] as String? ?? 'Сценка');
    }
    add(LessonKind.boss, (c) => _boss(u, c));
    return out;
  }

  /// Endless practice for the feed once a unit is finished.
  Lesson review(CourseUnit u, int seed) {
    final kinds = <LessonKind>[
      LessonKind.quizRu,
      if (u.words.length >= 4) LessonKind.pairs,
      if (u.words.length + u.phrases.length >= 4) LessonKind.swipe,
      LessonKind.quizHy,
      if (u.sentences.length >= 2) LessonKind.build,
      if (u.gaps.length >= 3) LessonKind.gaps,
      if (_spellable(u.words).length >= 3) LessonKind.spell,
    ];
    if (u.letters.isNotEmpty) {
      kinds
        ..clear()
        ..addAll([LessonKind.mixed, LessonKind.letterPairs, if (u.words.length >= 3) LessonKind.read]);
    }
    final kind = kinds[seed % kinds.length];
    Map<String, dynamic> b(LessonContext c) {
      final json = switch (kind) {
        LessonKind.pairs => _pairs(u, c),
        LessonKind.swipe => _swipe(u, c),
        LessonKind.quizHy => _quizHy(u, c),
        LessonKind.build => _build(u, c),
        LessonKind.gaps => _gaps(u, c),
        LessonKind.spell => _spell(u, c),
        LessonKind.mixed => _tinderLetters(u, c, 'mixed'),
        LessonKind.letterPairs => _letterPairs(u, c),
        LessonKind.read => _read(u, c),
        _ => _quizRu(u, c, [...u.words, ...u.phrases], count: 7),
      };
      return {...json, 'id': '${u.id}.review', 'topic': '${u.emoji} ${u.title} · Повторение', 'reward': 15};
    }

    return Lesson(
      id: '${u.id}.review',
      unit: u,
      index: -1,
      kind: LessonKind.review,
      title: '${LessonKind.review.title}: ${kind.title}',
      builder: b,
    );
  }

  // --- Shared helpers -------------------------------------------------------

  math.Random _rnd(CourseUnit u, LessonContext c, String salt) {
    var h = c.seed * 7919;
    for (final r in '${u.id}.$salt'.runes) {
      h = (h * 31 + r) & 0x3fffffff;
    }
    return math.Random(h);
  }

  Map<String, dynamic> _base(
    CourseUnit u,
    LessonKind kind,
    String type, {
    required double time,
    required int reward,
    String? title,
  }) {
    final notes = u.notes;
    return {
      'id': '${u.id}.${kind.name}',
      'type': type,
      'topic': '${u.emoji} ${u.title}',
      'title': title ?? kind.title,
      'subtitle': u.subtitle,
      'howTo': kind.howTo,
      'background': u.background,
      'palette': u.palette,
      'host': u.host,
      'hostName': u.hostName,
      'hostEmoji': u.hostEmoji,
      'timeLimit': time,
      'reward': reward,
      if (notes.isNotEmpty) 'funFact': notes[kind.index % notes.length],
    };
  }

  /// Picks [n] values from [pool] that differ from [right] (case-insensitive).
  List<String> _distinct(Iterable<String> pool, String right, int n, math.Random rnd) {
    final seen = {right.toLowerCase()};
    final out = <String>[];
    final list = pool.toList()..shuffle(rnd);
    for (final v in list) {
      if (out.length >= n) break;
      if (seen.add(v.toLowerCase())) out.add(v);
    }
    return out;
  }

  /// Distractors: same unit first, then the whole course.
  List<String> _wrongs(Iterable<String> unitPool, Iterable<String> globalPool, String right, int n, math.Random rnd) {
    final local = _distinct(unitPool, right, n, rnd);
    if (local.length >= n) return local;
    final more = _distinct(globalPool.where((g) => !local.contains(g)), right, n - local.length, rnd);
    return [...local, ...more];
  }

  Map<String, dynamic> _choice(String prompt, String right, List<String> wrongs, {Map<String, String>? subs}) => {
    'kind': 'choice',
    'prompt': prompt,
    'options': [
      {'text': right, if (subs?[right] != null) 'sub': subs![right], 'ok': true},
      for (final w in wrongs) {'text': w, if (subs?[w] != null) 'sub': subs![w]},
    ],
  };

  List<VocabItem> _sample(List<VocabItem> items, int n, math.Random rnd) => ([...items]..shuffle(rnd)).take(n).toList();

  bool _isWord(VocabItem v) => v.hy.split(' ').length == 1;

  Map<String, dynamic> _qRu(CourseUnit u, VocabItem it, LessonContext c, math.Random rnd) {
    final phrase = u.phrases.contains(it);
    final unitPool = (phrase ? u.phrases : u.words).map((w) => w.ru);
    final global = (phrase ? course.allPhrases : course.allWords).map((w) => w.ru);
    final hint = c.hints && it.tr.isNotEmpty ? ' (${it.tr})' : '';
    return _choice('Что значит «${it.hy}»$hint?', it.ru, _wrongs(unitPool, global, it.ru, 2, rnd));
  }

  Map<String, dynamic> _qHy(CourseUnit u, VocabItem it, LessonContext c, math.Random rnd) {
    final phrase = u.phrases.contains(it);
    final unitItems = phrase ? u.phrases : u.words;
    final globalItems = phrase ? course.allPhrases : course.allWords;
    final wrongs = _wrongs(unitItems.map((w) => w.hy), globalItems.map((w) => w.hy), it.hy, 2, rnd);
    final subs =
        c.hints
            ? {
              for (final w in [...globalItems, ...unitItems]) w.hy: w.tr,
            }
            : null;
    return _choice('Как по-армянски «${it.ru}»?', it.hy, wrongs, subs: subs);
  }

  Map<String, dynamic> _qGap(GapItem g) => _choice(
    'Вставь пропуск:\n${g.q}${g.ru.isNotEmpty ? '\n(${g.ru})' : ''}',
    g.a,
    g.opts.where((o) => o != g.a).toList(),
  );

  Map<String, dynamic> _reaction(CourseUnit u, LessonKind kind, List<Map<String, dynamic>> beats, {double min = .6}) =>
      {
        ..._base(u, kind, 'yerevan_reaction', time: 6.0 * beats.length + 6, reward: kind == LessonKind.boss ? 60 : 30),
        'beats': beats,
        'minAccuracy': min,
      };

  // --- Alphabet --------------------------------------------------------------

  List<ArmLetter> _letterObjs(CourseUnit u) => u.letters.map(letterByUpper).whereType<ArmLetter>().toList();

  Map<String, dynamic> _letters(CourseUnit u, LessonContext c) => {
    ..._base(u, LessonKind.letters, 'learn_cards', time: 60, reward: 25),
    'untimed': true,
    'checkPrompt': 'Как читается «%s»?',
    'cards': [
      for (final n in u.notes.take(1)) {'kind': 'note', 'title': 'Как читать', 'text': n},
      for (final l in _letterObjs(u))
        {'hy': '${l.upper} ${l.lower}', 'tr': l.translit, 'ru': '«${l.name}» · ${l.sound}'},
    ],
  };

  Map<String, dynamic> _tinderLetters(CourseUnit u, LessonContext c, String ask) {
    final kind = switch (ask) {
      'name' => LessonKind.name,
      'mixed' => LessonKind.mixed,
      _ => LessonKind.sound,
    };
    return {
      ..._base(u, kind, 'tinder_alphabet', time: 16, reward: 30),
      'letters': u.letters,
      'cards': ask == 'mixed' ? 10 : 8,
      'ask': ask,
      'minAccuracy': .6,
    };
  }

  Map<String, dynamic> _letterPairs(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'lpairs');
    final letters = ([..._letterObjs(u)]..shuffle(rnd)).take(10).toList();
    return {
      ..._base(u, LessonKind.letterPairs, 'pair_match', time: letters.length * 3.0 + 4, reward: 30),
      'perRound': 5,
      'pairs': [
        for (final l in letters) {'a': l.upper, 'b': l.sound},
      ],
    };
  }

  Map<String, dynamic> _read(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'read');
    final alphaWords = [
      for (final x in course.units)
        if (x.letters.isNotEmpty) ...x.words,
    ];
    final beats = [
      for (final w in _sample(u.words, 6, rnd))
        rnd.nextInt(3) == 0
            ? _qRu(u, w, const LessonContext(hints: true), rnd)
            : _choice(
              'Прочитай: ${w.hy}',
              w.tr,
              _wrongs(u.words.map((x) => x.tr), alphaWords.map((x) => x.tr), w.tr, 2, rnd),
            ),
    ];
    return _reaction(u, LessonKind.read, beats);
  }

  // --- Vocabulary --------------------------------------------------------------

  Map<String, dynamic> _learn(CourseUnit u, LessonContext c, List<VocabItem> part, {required bool withNotes}) {
    final grammar = u.skill == Skill.grammar;
    return {
      ..._base(u, LessonKind.learn, 'learn_cards', time: 60, reward: 25),
      'untimed': true,
      'cards': [
        if (withNotes && grammar)
          for (final n in u.notes) {'kind': 'note', 'text': n},
        for (final w in part) w.toJson(),
        if (withNotes && !grammar && u.notes.isNotEmpty)
          {'kind': 'note', 'title': 'Полезно знать', 'text': u.notes.first},
      ],
    };
  }

  Map<String, dynamic> _learnPhrases(CourseUnit u, LessonContext c) => {
    ..._base(u, LessonKind.phrases, 'learn_cards', time: 60, reward: 25),
    'untimed': true,
    'checkEvery': 2,
    'cards': [for (final p in u.phrases) p.toJson()],
  };

  Map<String, dynamic> _quizRu(CourseUnit u, LessonContext c, List<VocabItem> items, {int count = 6}) {
    final rnd = _rnd(u, c, 'qru${items.length}');
    return _reaction(u, LessonKind.quizRu, [for (final w in _sample(items, count, rnd)) _qRu(u, w, c, rnd)]);
  }

  Map<String, dynamic> _quizHy(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'qhy');
    return _reaction(u, LessonKind.quizHy, [for (final w in _sample(u.words, 7, rnd)) _qHy(u, w, c, rnd)]);
  }

  Map<String, dynamic> _pairs(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'pairs');
    final seenHy = <String>{};
    final seenRu = <String>{};
    final picked =
        [
          for (final w in [...u.words]..shuffle(rnd))
            if (seenHy.add(w.hy) && seenRu.add(w.ru)) w,
        ].take(10).toList();
    return {
      ..._base(u, LessonKind.pairs, 'pair_match', time: picked.length * 3.2 + 4, reward: 30),
      'perRound': 5,
      'pairs': [
        for (final w in picked) {'a': w.hy, 'b': w.ru},
      ],
    };
  }

  Map<String, dynamic> _swipe(CourseUnit u, LessonContext c) => {
    ..._base(u, LessonKind.swipe, 'tinder_alphabet', time: 20, reward: 30),
    'ask': 'words',
    'cards': 10,
    'minAccuracy': .6,
    'words': [
      for (final w in [...u.words, ...u.phrases]) w.toJson(),
    ],
  };

  static bool _spellableWord(String hy) {
    // The ligature և upper-cases to two letters (ԵՒ), which would confuse spelling.
    if (hy.contains(' ') || hy.contains('և')) return false;
    final tiles = splitArmenianWord(hy);
    return tiles.length >= 2 && tiles.length <= 8 && tiles.every((t) => t == 'ՈՒ' || letterByUpper(t) != null);
  }

  List<VocabItem> _spellable(List<VocabItem> words) => words.where((w) => _spellableWord(w.hy)).toList();

  Map<String, dynamic> _spell(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'spell');
    final words = _sample(_spellable(u.words), 4, rnd);
    return {
      ..._base(u, LessonKind.spell, 'word_battle', time: 12.0 * words.length, reward: 40),
      'fortressHp': 3,
      'enemyTime': 9,
      'hint': false,
      'gridSize': 12,
      'words': [for (final w in words) w.toJson()],
    };
  }

  Map<String, dynamic> _gaps(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'gaps');
    final gaps = ([...u.gaps]..shuffle(rnd)).take(6);
    return _reaction(u, LessonKind.gaps, [for (final g in gaps) _qGap(g)]);
  }

  Map<String, dynamic> _build(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'build');
    final sentences = ([...u.sentences]..shuffle(rnd)).take(5).toList();
    return {
      ..._base(u, LessonKind.build, 'sentence_builder', time: 15.0 * sentences.length, reward: 40),
      'sentences': sentences,
      'extra': 2,
      'distractors': [
        for (final w in u.words)
          if (_isWord(w)) w.hy,
      ],
    };
  }

  Map<String, dynamic> _boss(CourseUnit u, LessonContext c) {
    final rnd = _rnd(u, c, 'boss');
    final beats = <Map<String, dynamic>>[];
    if (u.letters.isNotEmpty) {
      for (final l in (_letterObjs(u)..shuffle(rnd)).take(5)) {
        final wrong = _distinct(armenianAlphabet.map((x) => x.sound), l.sound, 2, rnd);
        beats.add(_choice('Какой звук у буквы ${l.upper}?', l.sound, wrong));
      }
      for (final w in _sample(u.words, 4, rnd)) {
        beats.add(_choice('Прочитай: ${w.hy}', w.tr, _distinct(u.words.map((x) => x.tr), w.tr, 2, rnd)));
      }
    } else {
      for (final w in _sample(u.words, 4, rnd)) {
        beats.add(_qRu(u, w, c, rnd));
      }
      for (final w in _sample(u.words, 3, rnd)) {
        beats.add(_qHy(u, w, c, rnd));
      }
      for (final p in _sample(u.phrases, 2, rnd)) {
        beats.add(rnd.nextBool() ? _qRu(u, p, c, rnd) : _qHy(u, p, c, rnd));
      }
      for (final g in ([...u.gaps]..shuffle(rnd)).take(3)) {
        beats.add(_qGap(g));
      }
    }
    beats.shuffle(rnd);
    return _reaction(u, LessonKind.boss, beats, min: .7);
  }
}
