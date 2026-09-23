import 'dart:io';
import 'dart:math' as math;

import 'package:aybben/course/course.dart';
import 'package:aybben/course/lesson_generator.dart';
import 'package:aybben/engine/difficulty.dart';
import 'package:aybben/engine/level_repository.dart';
import 'package:aybben/engine/mini_game_controller.dart';
import 'package:aybben/engine/mini_game_host.dart';
import 'package:aybben/engine/mini_game_level.dart';
import 'package:aybben/features/meta/player_state.dart';
import 'package:aybben/games/games.dart';
import 'package:aybben/games/learn_cards/learn_cards_game.dart';
import 'package:aybben/games/pair_match/pair_match_game.dart';
import 'package:aybben/games/sentence_builder/sentence_builder_game.dart';
import 'package:aybben/games/tinder_alphabet/tinder_alphabet_game.dart';
import 'package:aybben/games/word_battle/word_battle_game.dart';
import 'package:aybben/games/yerevan_reaction/yerevan_reaction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'course_test.dart' show loadCourse;

/// Plays each mini-game through the real host widget, the way a player would.
void main() {
  late List<MiniGameLevel> scenes;
  late Course course;

  setUpAll(() {
    registerBuiltInGames();
    scenes = parseLevels(File('assets/data/levels.json').readAsStringSync());
    course = loadCourse();
  });

  T lesson<T extends MiniGameLevel>(String id) => course.lesson(id)!.build(const LessonContext()) as T;

  GameResult? lastResult;
  var nextCalled = 0;

  Future<void> pumpHost(WidgetTester tester, MiniGameLevel level, {Difficulty difficulty = Difficulty.standard}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    lastResult = null;
    nextCalled = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: MiniGameHost(
              level: level,
              feedIndex: 0,
              active: true,
              completed: false,
              difficulty: difficulty,
              onResult: (r, replay) {
                lastResult = r;
                return RewardSummary(coins: r.won ? level.reward : 0);
              },
              onNext: () => nextCalled++,
              onSkip: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Тапни, чтобы начать'));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> teardownTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('Tinder-Alphabet: answering every card right wins', (tester) async {
    final level = lesson<TinderAlphabetLevel>('abc1.sound');
    await pumpHost(tester, level);

    // Same seed as the host uses for attempt 0 -> same deck the game shows.
    final deck = buildDeck(level, math.Random(0));
    for (final card in deck) {
      expect(find.text(card.front), findsWidgets);
      await tester.tap(find.text(card.isTrue ? 'Да' : 'Нет'));
      await tester.pump(); // starts the fly-out animation
      await tester.pump(const Duration(milliseconds: 350));
    }
    await tester.pump(const Duration(milliseconds: 500));

    expect(lastResult?.won, isTrue);
    expect(lastResult!.correct, deck.length);
    expect(lastResult!.bestCombo, deck.length);
    expect(find.textContaining('Идеально'), findsOneWidget);

    // Result card auto-advances the feed.
    await tester.pump(const Duration(seconds: 5));
    expect(nextCalled, 1);
    await teardownTree(tester);
  });

  testWidgets('Tinder-Alphabet: swipe gesture answers too', (tester) async {
    final level = lesson<TinderAlphabetLevel>('abc1.sound');
    await pumpHost(tester, level);
    final deck = buildDeck(level, math.Random(0));

    await tester.fling(find.text(deck.first.front).last, Offset(deck.first.isTrue ? 300 : -300, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2/${deck.length}'), findsOneWidget);
    await teardownTree(tester);
  });

  testWidgets('Tinder-Alphabet: running out of time loses at full difficulty', (tester) async {
    final level = lesson<TinderAlphabetLevel>('abc1.sound');
    await pumpHost(tester, level);
    await tester.pump(Duration(seconds: level.timeLimit.ceil() + 1));
    expect(lastResult?.won, isFalse);
    expect(find.text('Ещё раз'), findsOneWidget);

    // Retry starts a fresh round.
    await tester.tap(find.text('Ещё раз'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1/${level.cards}'), findsOneWidget);
    await teardownTree(tester);
  });

  testWidgets('Beginners have no countdown: time never runs out', (tester) async {
    final level = lesson<TinderAlphabetLevel>('abc1.sound');
    await pumpHost(tester, level, difficulty: Difficulty.forProgress(completedLessons: 0));
    expect(find.textContaining('без спешки'), findsOneWidget);
    await tester.pump(Duration(seconds: level.timeLimit.ceil() * 4));
    expect(lastResult, isNull);
    await teardownTree(tester);
  });

  testWidgets('Word battle: spelling every word defends the fortress', (tester) async {
    final level = scenes.whereType<WordBattleLevel>().first;
    await pumpHost(tester, level);

    for (final word in level.words) {
      for (final letter in word.tiles) {
        // Slots come first in the tree, grid tiles last.
        await tester.tap(find.text(letter).last);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pump(const Duration(milliseconds: 800));
    }
    await tester.pump(const Duration(milliseconds: 300));

    expect(lastResult?.won, isTrue);
    expect(lastResult!.wrong, 0);
    await teardownTree(tester);
  });

  testWidgets('Word battle: enemies reaching the wall lose the game', (tester) async {
    final level = scenes.whereType<WordBattleLevel>().first;
    await pumpHost(tester, level);
    for (var i = 0; i < 30 && lastResult == null; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(lastResult?.won, isFalse);
    expect(lastResult?.reason, 'Крепость пала!');
    await teardownTree(tester);
  });

  testWidgets('Word battle: enemies walk slower for beginners', (tester) async {
    final level = scenes.whereType<WordBattleLevel>().first;
    await pumpHost(tester, level, difficulty: Difficulty.forProgress(completedLessons: 0));
    // At full speed three enemies break the wall in ~21 s; beginners survive it.
    await tester.pump(const Duration(seconds: 25));
    expect(lastResult, isNull);
    await teardownTree(tester);
  });

  testWidgets('Yerevan reaction: choices, pops and QTE', (tester) async {
    final level = scenes.whereType<ReactionLevel>().first;
    await pumpHost(tester, level);

    for (var step = 0; step < 400 && lastResult == null; step++) {
      await tester.pump(const Duration(milliseconds: 50));
      final beatIndex = _currentBeat(tester, level);
      if (beatIndex == null) continue;
      final beat = level.beats[beatIndex];
      switch (beat) {
        case ChoiceBeat b:
          final ok = b.options.firstWhere((o) => o.ok).text;
          if (find.text(ok).evaluate().isNotEmpty) {
            await tester.tap(find.text(ok), warnIfMissed: false);
          }
        case PopBeat b:
          for (final item in b.items.where((i) => !i.bad)) {
            final f = find.text(item.emoji);
            if (f.evaluate().isNotEmpty) await tester.tap(f.first, warnIfMissed: false);
          }
        case QteBeat b:
          if (find.text('ЖМИ!').evaluate().isNotEmpty) await tester.tap(find.text(b.word));
      }
    }
    await tester.pump(const Duration(milliseconds: 300));

    expect(lastResult?.won, isTrue, reason: 'result: ${lastResult?.reason}');
    expect(lastResult!.correct, greaterThan(3));
    await teardownTree(tester);
  });

  testWidgets('Learn cards: study every card, pass the checks, no timer', (tester) async {
    final level = lesson<LearnCardsLevel>('greet.learn');
    await pumpHost(tester, level);
    expect(find.textContaining('без спешки'), findsOneWidget);

    final steps = buildLearnSteps(level, math.Random(0));
    expect(steps.whereType<CheckStep>(), isNotEmpty);
    for (final step in steps) {
      switch (step) {
        case CardStep(:final card):
          expect(find.text(card.isNote ? card.text : card.hy), findsWidgets);
          await tester.tap(find.textContaining(RegExp(r'^(Дальше|Понятно|Готово)$')));
        case CheckStep s:
          expect(find.text(s.prompt), findsWidgets);
          await tester.tap(find.text(s.target.ru).last);
          await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(lastResult?.won, isTrue);
    expect(lastResult!.wrong, 0);
    await teardownTree(tester);
  });

  testWidgets('Pair match: matching all pairs wins, a wrong pair counts as a mistake', (tester) async {
    final level = lesson<PairMatchLevel>('food.pairs');
    await pumpHost(tester, level);
    final rounds = buildRounds(level, math.Random(0));

    var firstMove = true;
    for (final round in rounds) {
      for (final p in round) {
        if (firstMove) {
          // One deliberate mistake: left word with someone else's translation.
          final other = round.firstWhere((o) => o != p);
          await tester.tap(find.text(p.a));
          await tester.tap(find.text(other.b));
          await tester.pump(const Duration(milliseconds: 500));
          firstMove = false;
        }
        await tester.tap(find.text(p.a));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text(p.b));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(lastResult?.won, isTrue);
    expect(lastResult!.correct, level.pairs.length);
    expect(lastResult!.wrong, 1);
    await teardownTree(tester);
  });

  testWidgets('Sentence builder: word order is checked, alternatives accepted', (tester) async {
    final level = lesson<SentenceBuilderLevel>('g_present.build');
    await pumpHost(tester, level);

    for (final s in level.sentences) {
      expect(find.text(s.ru), findsOneWidget);
      // Use the alternative word order when there is one.
      final answer = s.answers.last;
      for (final w in answer) {
        await tester.tap(find.text(w).last);
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.pump(const Duration(milliseconds: 1000));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(lastResult?.won, isTrue, reason: lastResult?.reason);
    expect(lastResult!.wrong, 0);
    await teardownTree(tester);
  });

  testWidgets('Sentence builder: a wrong order shows the right answer', (tester) async {
    final level = lesson<SentenceBuilderLevel>('greet.build');
    await pumpHost(tester, level);
    final s = level.sentences.first;
    for (final w in s.tiles.reversed) {
      await tester.tap(find.text(w).last);
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('✓ ${s.hy}'), findsOneWidget);
    await teardownTree(tester);
  });
}

/// Finds which beat is on screen by its prompt text.
int? _currentBeat(WidgetTester tester, ReactionLevel level) {
  for (var i = level.beats.length - 1; i >= 0; i--) {
    if (find.text(level.beats[i].prompt).evaluate().isNotEmpty) return i;
  }
  return null;
}
