import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/assets/app_assets.dart';
import '../core/assets/asset_registry.dart';
import '../core/l10n/l10n.dart';
import '../features/meta/player_state.dart' show langProvider;
import '../engine/level_repository.dart';
import 'lesson_generator.dart';

/// The learning course: sections → units (topics) → generated lessons.
///
/// Content lives in `assets/data/course/*.json` (one file per section, order
/// in `index.json`). Each unit only lists *what* to learn — words, phrases,
/// sentences, gap exercises, rules — and [LessonGenerator] turns that into
/// a sequence of mini-game lessons.

const kCourseDir = 'assets/data/course';

/// Content files are Russian with English alongside: `en` next to a `ru`
/// translation, `<key>_en` next to any other Russian `<key>`. Returns the tree
/// with only [lang] left in the plain keys.
Object? localizeContent(Object? node, LearnerLang lang) {
  if (node is List) return [for (final v in node) localizeContent(v, lang)];
  if (node is! Map) return node;
  final english = lang == LearnerLang.en;
  final out = <String, dynamic>{};
  for (final MapEntry(:key as String, :value) in node.entries) {
    if (key == 'en' || key.endsWith('_en')) continue;
    final other = node[key == 'ru' ? 'en' : '${key}_en'];
    out[key] = localizeContent(english && other != null ? other : value, lang);
    if (key == 'ru' && node['tr'] != null && other != null) out['otherRu'] = english ? value : other;
  }
  return out;
}

/// Which part of the language a unit trains (drives the progress screen).
enum Skill {
  alphabet(L('Алфавит', 'Alphabet'), '🔤', 'ico_s_alphabet'),
  vocab(L('Лексика', 'Vocabulary'), '📚', 'ico_books'),
  grammar(L('Грамматика', 'Grammar'), '🧩', 'ico_s_grammar1'),
  speaking(L('Разговор', 'Speaking'), '🗣', 'ico_speech');

  const Skill(this._label, this.emoji, this.icon);

  final L _label;
  String get label => _label.text;
  final String emoji;

  /// Art icon in assets/icons/ ([emoji] is the fallback).
  final String icon;
}

class VocabItem {
  const VocabItem({required this.hy, this.tr = '', required this.ru, this.emoji, this.alt});

  VocabItem.fromJson(Map<String, dynamic> j)
    : hy = j['hy'] as String,
      tr = j['tr'] as String? ?? '',
      ru = j['ru'] as String,
      emoji = j['e'] as String?,
      alt = j['otherRu'] as String?;

  final String hy;
  final String tr;
  /// The translation in the learner's language (Russian or English).
  final String ru;
  final String? emoji;

  /// The course translation in the other language; not saved with user decks.
  final String? alt;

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
      _background = j['background'] as String? ?? section.background,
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
  final String _background;

  /// The topic's own scene (`bg_u_<id>`, tools/art/jobs.py); while its art is missing, the shared one
  /// from the JSON (unit, else section).
  String get background {
    final own = 'bg_u_$id';
    return AssetRegistry.instance.has(AppAssets.background(own)) ? own : _background;
  }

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
      hostName = j['hostName'] as String? ?? tr('Арам', 'Aram'),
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
    Map<String, dynamic> read(String source) => localizeContent(jsonDecode(source), L10n.lang) as Map<String, dynamic>;
    final sections = [for (final f in sectionFiles) CourseSection.fromJson(read(f))];
    final levels = read(levelsJson)['levels'] as List;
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
  // Translations are resolved while parsing, so a new language means a new course.
  ref.watch(langProvider);
  final index = jsonDecode(await rootBundle.loadString('$kCourseDir/index.json')) as Map<String, dynamic>;
  final files = <String>[
    for (final f in (index['sections'] as List).cast<String>()) await rootBundle.loadString('$kCourseDir/$f'),
  ];
  return Course.parse(files, await rootBundle.loadString(kLevelsAsset));
});
