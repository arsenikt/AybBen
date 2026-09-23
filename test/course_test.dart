import 'dart:convert';
import 'dart:io';

import 'package:aybben/core/widgets/art_icon.dart';
import 'package:aybben/course/course.dart';
import 'package:aybben/course/lesson_generator.dart';
import 'package:aybben/data/armenian_alphabet.dart';
import 'package:aybben/engine/difficulty.dart';
import 'package:aybben/games/games.dart';
import 'package:aybben/games/sentence_builder/sentence_builder_game.dart';
import 'package:aybben/games/word_battle/word_battle_game.dart';
import 'package:aybben/games/yerevan_reaction/yerevan_reaction_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the course the same way the app does, but from disk.
Course loadCourse() {
  final index = jsonDecode(File('assets/data/course/index.json').readAsStringSync()) as Map<String, dynamic>;
  final files = [
    for (final f in (index['sections'] as List).cast<String>()) File('assets/data/course/$f').readAsStringSync(),
  ];
  return Course.parse(files, File('assets/data/levels.json').readAsStringSync());
}

void main() {
  late Course course;

  setUpAll(() {
    registerBuiltInGames();
    course = loadCourse();
  });

  test('the course is big: many units, hundreds of lessons and words', () {
    expect(course.sections.length, greaterThanOrEqualTo(8));
    expect(course.units.length, greaterThanOrEqualTo(40));
    expect(course.lessonCount, greaterThanOrEqualTo(350));
    final words = {
      for (final u in course.units) ...[...u.words, ...u.phrases].map((w) => w.hy),
    };
    expect(words.length, greaterThanOrEqualTo(500));
    for (final skill in Skill.values) {
      expect(course.units.where((u) => u.skill == skill), isNotEmpty, reason: skill.name);
    }
  });

  test('ids are unique and every scene exists', () {
    final unitIds = course.units.map((u) => u.id).toList();
    expect(unitIds.toSet().length, unitIds.length);
    final lessonIds = [for (final u in course.units) ...u.lessons.map((l) => l.id)];
    expect(lessonIds.toSet().length, lessonIds.length);
    for (final u in course.units) {
      for (final s in u.scenes) {
        expect(course.scenes, contains(s), reason: '${u.id} → $s');
      }
      expect(u.lessons.first.index, 0);
      expect(u.lessons.last.kind, LessonKind.boss, reason: u.id);
    }
  });

  test('the alphabet units teach all 38 letters, reading only known ones', () {
    final alphabetUnits = course.units.where((u) => u.letters.isNotEmpty).toList();
    final taught = [for (final u in alphabetUnits) ...u.letters];
    expect(taught.toSet(), armenianAlphabet.map((l) => l.upper).toSet());
    expect(taught.length, 38);

    final known = <String>{};
    for (final u in alphabetUnits) {
      known.addAll(u.letters);
      for (final w in u.words.where((w) => w.hy != 'և' && w.hy != 'Երևան')) {
        for (final t in splitArmenianWord(w.hy)) {
          final letters = t == 'ՈՒ' ? ['Ո', 'Ւ'] : [t];
          expect(known.containsAll(letters), isTrue, reason: '${u.id}: ${w.hy} uses $t too early');
        }
      }
    }
  });

  test('every section, topic, lesson kind and skill has its 3D icon', () {
    final icons = [
      for (final s in course.sections) s.icon,
      for (final u in course.units)
        if (u.letters.isEmpty) u.icon,
      for (final k in LessonKind.values) k.icon,
      for (final s in Skill.values) s.icon,
    ];
    final missing = icons.where((i) => !File('assets/icons/$i.webp').existsSync()).toList();
    expect(missing, isEmpty);
  });

  test('every word emoji has a 3D picture (keycap digits are drawn on a tile)', () {
    final emojis = {
      for (final u in course.units)
        for (final w in [...u.words, ...u.phrases])
          if (w.emoji != null && !w.emoji!.runes.contains(0x20E3) && w.emoji != '֏' && w.emoji != '％') w.emoji!,
    };
    final missing = emojis.where((e) => !File('assets/icons/${wordIconKey(e)}.webp').existsSync()).toList();
    expect(missing, isEmpty);
  });

  test('gap exercises are well-formed', () {
    for (final u in course.units) {
      for (final g in u.gaps) {
        expect(g.q, contains('___'), reason: g.q);
        expect(g.opts, isNot(contains(g.a)), reason: g.q);
        expect(g.opts, isNotEmpty);
      }
    }
  });

  test('every lesson builds for beginners and experts, with valid content', () {
    for (final u in course.units) {
      for (final l in u.lessons) {
        for (final ctx in const [LessonContext(seed: 0, hints: true), LessonContext(seed: 7, hints: false)]) {
          final level = l.build(ctx);
          expect(level.id, isNotEmpty);
          switch (level) {
            case ReactionLevel r:
              expect(r.beats, isNotEmpty, reason: l.id);
              for (final b in r.beats.whereType<ChoiceBeat>()) {
                expect(b.options.where((o) => o.ok), hasLength(1), reason: '${l.id}: ${b.prompt}');
                expect(b.options.length, greaterThanOrEqualTo(2), reason: '${l.id}: ${b.prompt}');
                final texts = b.options.map((o) => o.text.toLowerCase()).toList();
                expect(texts.toSet().length, texts.length, reason: '${l.id}: duplicate options in ${b.prompt}');
              }
            case WordBattleLevel w:
              expect(w.words, isNotEmpty);
              for (final word in w.words) {
                for (final t in word.tiles) {
                  expect(t == 'ՈՒ' || letterByUpper(t) != null, isTrue, reason: '${l.id}: ${word.hy}');
                }
              }
            case SentenceBuilderLevel s:
              for (final sentence in s.sentences) {
                expect(sentence.tiles.length, greaterThanOrEqualTo(2), reason: '${l.id}: ${sentence.hy}');
              }
            default:
              break;
          }
        }
      }
    }
  });

  test('review pages cycle through different mechanics', () {
    final u = course.unit('food')!;
    final kinds = {for (var i = 0; i < 12; i++) course.generator.review(u, i).build(const LessonContext()).type};
    expect(kinds.length, greaterThanOrEqualTo(4));
  });

  group('difficulty grows with progress', () {
    test('beginners play without a timer', () {
      final d = Difficulty.forProgress(completedLessons: 0);
      expect(d.untimed, isTrue);
      expect(d.penaltyScale, 0);
      expect(d.hints, isTrue);
    });

    test('time pressure rises tier by tier', () {
      final scales = [
        for (final n in Difficulty.tierThresholds.skip(1)) Difficulty.forProgress(completedLessons: n).timeScale,
      ];
      for (var i = 1; i < scales.length; i++) {
        expect(scales[i], lessThan(scales[i - 1]));
      }
      expect(Difficulty.forProgress(completedLessons: 500).timeScale, 1);
    });

    test('failing a lesson softens it, calm mode switches timers off', () {
      final base = Difficulty.forProgress(completedLessons: 120);
      final assisted = Difficulty.forProgress(completedLessons: 120, fails: 2);
      expect(assisted.timeScale, greaterThan(base.timeScale));
      expect(assisted.assisted, isTrue);
      expect(Difficulty.forProgress(completedLessons: 120, fails: 3).untimed, isTrue);
      expect(Difficulty.forProgress(completedLessons: 120, calm: true).untimed, isTrue);
    });
  });
}
