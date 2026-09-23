import 'dart:io';
import 'dart:math' as math;

import 'package:aybben/course/lesson_generator.dart';
import 'package:aybben/data/armenian_alphabet.dart';
import 'package:aybben/engine/level_repository.dart';
import 'package:aybben/engine/mini_game_registry.dart';
import 'package:aybben/games/games.dart';
import 'package:aybben/games/sentence_builder/sentence_builder_game.dart';
import 'package:aybben/games/tinder_alphabet/tinder_alphabet_game.dart';
import 'package:aybben/games/word_battle/word_battle_game.dart';
import 'package:aybben/games/yerevan_reaction/yerevan_reaction_game.dart';
import 'package:flutter_test/flutter_test.dart';

import 'course_test.dart' show loadCourse;

void main() {
  setUpAll(registerBuiltInGames);

  test('handcrafted scenes parse through the registry', () {
    final levels = parseLevels(File('assets/data/levels.json').readAsStringSync());
    expect(levels, hasLength(6));
    expect(levels.whereType<WordBattleLevel>(), hasLength(3));
    expect(levels.whereType<ReactionLevel>(), hasLength(3));
    expect(MiniGameRegistry.all, hasLength(6));
  });

  test('every battle word only uses real alphabet letters', () {
    final levels = parseLevels(File('assets/data/levels.json').readAsStringSync());
    for (final l in levels.whereType<WordBattleLevel>()) {
      for (final w in l.words) {
        for (final t in w.tiles) {
          expect(t == 'ՈՒ' || letterByUpper(t) != null, isTrue, reason: '${w.hy}: $t');
        }
      }
    }
  });

  test('ու is kept as one tile', () {
    expect(splitArmenianWord('սուր'), ['Ս', 'ՈՒ', 'Ր']);
    expect(splitArmenianWord('հաղթանակ'), hasLength(8));
  });

  test('tinder deck mixes true and false cards', () {
    final lesson = loadCourse().lesson('abc1.sound')!;
    final level = lesson.build(const LessonContext()) as TinderAlphabetLevel;
    final deck = buildDeck(level, math.Random(1));
    expect(deck, hasLength(level.cards));
    for (final c in deck) {
      expect(level.letters, contains(c.front));
    }
    expect(deck.where((c) => c.isTrue), isNotEmpty);
    expect(deck.where((c) => !c.isTrue), isNotEmpty);
  });

  test('word swipe deck claims translations from the unit', () {
    final level = loadCourse().lesson('food.swipe')!.build(const LessonContext()) as TinderAlphabetLevel;
    final deck = buildDeck(level, math.Random(3));
    final byHy = {for (final w in level.words) w.hy: w.ru};
    for (final c in deck) {
      expect(byHy.containsKey(c.front), isTrue);
      expect(c.claim == byHy[c.front], c.isTrue);
    }
  });

  test('sentence tiles drop punctuation but keep the question mark ՞', () {
    expect(sentenceTiles('Բարև, ինչպե՞ս ես։'), ['Բարև', 'ինչպե՞ս', 'ես']);
    final s = BuildSentence.fromJson({
      'hy': 'Ես սուրճ եմ խմում',
      'ru': 'Я пью кофе',
      'alt': ['Ես խմում եմ սուրճ'],
    });
    expect(s.accepts(['Ես', 'սուրճ', 'եմ', 'խմում']), isTrue);
    expect(s.accepts(['Ես', 'խմում', 'եմ', 'սուրճ']), isTrue);
    expect(s.accepts(['սուրճ', 'Ես', 'եմ', 'խմում']), isFalse);
  });
}
