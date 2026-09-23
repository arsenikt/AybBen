import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/level_repository.dart';
import 'lesson_generator.dart';

/// The learning course: sections → units (topics) → generated lessons.
///
/// Content lives in `assets/data/course/*.json` (one file per section, order
/// in `index.json`). Each unit only lists *what* to learn — words, phrases,
/// sentences, gap exercises, rules — and [LessonGenerator] turns that into
/// a sequence of mini-game lessons.

const kCourseDir = 'assets/data/course';

/// Which part of the language a unit trains (drives the progress screen).
enum Skill {
  alphabet('Алфавит', '🔤', 'ico_s_alphabet'),
  vocab('Лексика', '📚', 'ico_books'),
  grammar('Грамматика', '🧩', 'ico_s_grammar1'),
  speaking('Разговор', '🗣', 'ico_speech');

  const Skill(this.label, this.emoji, this.icon);

  final String label;
  final String emoji;

  /// Art icon in assets/icons/ ([emoji] is the fallback).
  final String icon;
}

class VocabItem {
  const VocabItem({required this.hy, this.tr = '', required this.ru, this.emoji});

  VocabItem.fromJson(Map<String, dynamic> j)
    : hy = j['hy'] as String,
      tr = j['tr'] as String? ?? '',
      ru = j['ru'] as String,
      emoji = j['e'] as String?;

  final String hy;
  final String tr;
  final String ru;
  final String? emoji;

  Map<String, dynamic> toJson() => {'hy': hy, 'tr': tr, 'ru': ru, if (emoji != null) 'e': emoji};
}

/// A fill-in-the-gap grammar exercise: `q` contains `___`.
class GapItem {
  GapItem.fromJson(Map<String, dynamic> j)
    : q = j['q'] as String,
      a = j['a'] as String,
      opts = (j['opts'] as List).cast<String>(),
      ru = j['ru'] as String? ?? '';

  final String q;
  final String a;
  final List<String> opts;
  final String ru;
}

class CourseUnit {
  CourseUnit.fromJson(Map<String, dynamic> j, this.section)
    : id = j['id'] as String,
      title = j['title'] as String,
      subtitle = j['subtitle'] as String? ?? '',
      emoji = j['emoji'] as String? ?? '📘',
      skill = Skill.values.byName(j['skill'] as String? ?? 'vocab'),
      palette = j['palette'] as String? ?? section.palette,
      background = j['background'] as String? ?? section.background,
      host = j['host'] as String? ?? section.host,
      hostName = j['hostName'] as String? ?? section.hostName,
      hostEmoji = j['hostEmoji'] as String? ?? section.hostEmoji,
      letters = (j['letters'] as List?)?.cast<String>() ?? const [],
      words = _items(j['words']),
      phrases = _items(j['phrases']),
      sentences = (j['sentences'] as List?)?.cast<Map<String, dynamic>>() ?? const [],
      gaps = (j['gaps'] as List?)?.cast<Map<String, dynamic>>().map(GapItem.fromJson).toList() ?? const [],
      scenes = (j['scenes'] as List?)?.cast<String>() ?? const [],
      notes = (j['notes'] as List?)?.cast<String>() ?? const [];

  static List<VocabItem> _items(Object? raw) =>
      (raw as List?)?.cast<Map<String, dynamic>>().map(VocabItem.fromJson).toList() ?? const [];

  final CourseSection section;
  final String id;
  final String title;
  final String subtitle;
  final String emoji;

  /// Art icon in assets/icons/ ([emoji] is the fallback; alphabet units show their letter instead).
  String get icon => 'ico_u_$id';
  final Skill skill;
  final String palette;
  final String background;
  final String host;
  final String hostName;
  final String hostEmoji;

  /// Alphabet units: the letters taught (upper case).
  final List<String> letters;
  final List<VocabItem> words;
  final List<VocabItem> phrases;

  /// Raw `{hy, ru, alt?}` maps — passed straight to the sentence builder.
  final List<Map<String, dynamic>> sentences;
  final List<GapItem> gaps;

  /// Handcrafted levels from levels.json played as "Сценка" lessons.
  final List<String> scenes;

  /// Short rules / culture notes: the unit's cheat sheet.
  final List<String> notes;

  late final List<Lesson> lessons;
}

class CourseSection {
  CourseSection.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      title = j['title'] as String,
      subtitle = j['subtitle'] as String? ?? '',
      emoji = j['emoji'] as String? ?? '📘',
      level = j['level'] as String? ?? '',
      unlockAt = (j['unlockAt'] as num?)?.toInt() ?? 0,
      palette = j['palette'] as String? ?? 'sunset',
      background = j['background'] as String? ?? 'bg_yerevan_street',
      host = j['host'] as String? ?? 'char_aram',
      hostName = j['hostName'] as String? ?? 'Арам',
      hostEmoji = j['hostEmoji'] as String? ?? '😎' {
    units = [for (final u in (j['units'] as List).cast<Map<String, dynamic>>()) CourseUnit.fromJson(u, this)];
  }

  final String id;
  final String title;
  final String subtitle;
  final String emoji;
  String get icon => 'ico_s_$id';

  /// CEFR-ish label shown on the chip, e.g. "A1".
  final String level;

  /// Completed lessons needed before this section opens.
  final int unlockAt;
  final String palette;
  final String background;
  final String host;
  final String hostName;
  final String hostEmoji;
  late final List<CourseUnit> units;
}

class Course {
  Course(this.sections, this.scenes) {
    for (final u in units) {
      u.lessons = generator.lessonsFor(u);
    }
  }

  late final LessonGenerator generator = LessonGenerator(this);

  /// Parses section files (in order) plus the handcrafted levels.json.
  factory Course.parse(List<String> sectionFiles, String levelsJson) {
    final sections = [for (final f in sectionFiles) CourseSection.fromJson(jsonDecode(f) as Map<String, dynamic>)];
    final levels = (jsonDecode(levelsJson) as Map<String, dynamic>)['levels'] as List;
    final scenes = {for (final l in levels.cast<Map<String, dynamic>>()) l['id'] as String: l};
    return Course(sections, scenes);
  }

  final List<CourseSection> sections;

  /// Handcrafted level JSON by id.
  final Map<String, Map<String, dynamic>> scenes;

  late final List<CourseUnit> units = [for (final s in sections) ...s.units];
  late final Map<String, CourseUnit> _byId = {for (final u in units) u.id: u};
  late final Map<String, Lesson> _lessons = {
    for (final u in units)
      for (final l in u.lessons) l.id: l,
  };

  CourseUnit? unit(String id) => _byId[id];
  Lesson? lesson(String id) => _lessons[id];
  int get lessonCount => _lessons.length;

  /// Every vocabulary item in the course (distractor pool).
  late final List<VocabItem> allWords = [for (final u in units) ...u.words];
  late final List<VocabItem> allPhrases = [for (final u in units) ...u.phrases];
}

final courseProvider = FutureProvider<Course>((ref) async {
  final index = jsonDecode(await rootBundle.loadString('$kCourseDir/index.json')) as Map<String, dynamic>;
  final files = <String>[
    for (final f in (index['sections'] as List).cast<String>()) await rootBundle.loadString('$kCourseDir/$f'),
  ];
  return Course.parse(files, await rootBundle.loadString(kLevelsAsset));
});
