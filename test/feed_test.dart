import 'dart:math' as math;

import 'package:aybben/app.dart';
import 'package:aybben/course/lesson_generator.dart';
import 'package:aybben/engine/mini_game_controller.dart';
import 'package:aybben/features/meta/player_state.dart';
import 'package:aybben/games/games.dart';
import 'package:aybben/games/learn_cards/learn_cards_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'course_test.dart' show loadCourse;

void main() {
  setUpAll(registerBuiltInGames);
  // The asset cache keeps futures from the previous test's fake-async zone.
  setUp(rootBundle.clear);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    addTearDown(tester.view.reset);
  }

  /// Lets rootBundle futures (course JSON) complete inside the fake-async zone.
  Future<void> settleLoading(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A route push needs two frames: one offstage build, then the transition.
  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('home -> first lesson: untimed flashcards, then auto-advance to lesson 2', (tester) async {
    phone(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AybBenApp()));
    await settleLoading(tester);

    expect(find.text('Daily Challenge'), findsOneWidget);
    expect(find.text('ТЕКУЩАЯ ТЕМА'), findsOneWidget);
    await tester.tap(find.text('НАЧАТЬ'));
    await settleLoading(tester);

    expect(find.text('Урок 1/9'), findsOneWidget);
    expect(find.text('Тапни, чтобы начать'), findsOneWidget);
    expect(find.textContaining('Без таймера'), findsOneWidget);

    // Swiping up is blocked on an unfinished page.
    await tester.drag(find.byType(PageView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Урок 1/9'), findsOneWidget);

    await tester.tap(find.text('Тапни, чтобы начать'));
    await tester.pump(const Duration(milliseconds: 100));

    final lesson = loadCourse().lesson('abc1.letters')!;
    final level = lesson.build(const LessonContext()) as LearnCardsLevel;
    for (final step in buildLearnSteps(level, math.Random(0))) {
      if (step is CheckStep) {
        await tester.tap(find.text(step.target.ru).last);
        await tester.pump(const Duration(milliseconds: 700));
      } else {
        await tester.tap(find.textContaining(RegExp(r'^(Дальше|Понятно|Готово)$')));
      }
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(milliseconds: 500));

    final player = container.read(playerProvider);
    expect(player.isDone('abc1.letters'), isTrue);
    expect(player.lessonStars['abc1.letters'], 3);
    expect(player.xp, greaterThan(0));
    expect(player.coins, greaterThan(0));
    expect(player.currentUnit, 'abc1');

    // Result card counts down and scrolls to the next lesson by itself.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Урок 2/9'), findsOneWidget);
    expect(find.text('Звуки букв'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('learning path: sections, topics, unit tabs and progress screen', (tester) async {
    phone(tester);
    await tester.pumpWidget(const ProviderScope(child: AybBenApp()));
    await settleLoading(tester);

    await tester.tap(find.text('Путь изучения'));
    await settleLoading(tester);
    expect(find.text('Уровень 1 · Новичок'), findsOneWidget);
    expect(find.text('Буквы Ա Մ Ն Ս Տ Ր'), findsOneWidget);
    expect(find.text('ТЕКУЩАЯ ТЕМА'), findsOneWidget);

    // Switch to another section: the topics list follows.
    await tester.tap(find.text('Первые шаги'));
    await step(tester);
    expect(find.text('Привет!'), findsOneWidget);

    await tester.tap(find.text('Привет!'));
    await step(tester);
    expect(find.text('НАЧАТЬ ТЕМУ'), findsOneWidget);
    expect(find.text('СТАРТ'), findsOneWidget);
    await tester.tap(find.text('Словарь'));
    await step(tester);
    expect(find.text('բարև'), findsOneWidget);
    await tester.tap(find.text('Шпаргалка'));
    await step(tester);
    expect(find.textContaining('универсальное «привет»'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await step(tester);
    await tester.tap(find.text('Уровень 1 · Новичок'));
    await step(tester);
    expect(find.text('Мой прогресс'), findsOneWidget);
    expect(find.text('Активность за неделю'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  test('progress: stars, XP, streak, failures and review lessons', () {
    final course = loadCourse();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(playerProvider.notifier);
    final lesson = course.lesson('food.pairs')!;

    GameResult result({required bool won, int wrong = 0}) =>
        GameResult(won: won, score: 100, correct: 10, wrong: wrong, bestCombo: 5, timeLeft: 3);

    n.recordLesson(result(won: false), lesson: lesson, baseReward: 30);
    n.recordLesson(result(won: false), lesson: lesson, baseReward: 30);
    var p = container.read(playerProvider);
    expect(p.lessonFails[lesson.id], 2);
    expect(p.difficultyFor(lesson.id).assisted, isTrue);

    final first = n.recordLesson(result(won: true, wrong: 1), lesson: lesson, baseReward: 30);
    p = container.read(playerProvider);
    expect(first.coins, greaterThan(0));
    expect(p.lessonStars[lesson.id], 2);
    expect(p.lessonFails.containsKey(lesson.id), isFalse);
    expect(p.liveStreak(DateTime.now()), 1);

    // Replaying improves stars and gives practice XP, but no coins.
    final replay = n.recordLesson(result(won: true), lesson: lesson, baseReward: 30, replay: true);
    p = container.read(playerProvider);
    expect(replay.coins, 0);
    expect(replay.xp, greaterThan(0));
    expect(p.lessonStars[lesson.id], 3);
    expect(p.liveStreak(DateTime.now()), 1, reason: 'same day keeps the streak');

    // Review pages never count as completed lessons.
    final review = course.generator.review(lesson.unit, 20);
    n.recordLesson(result(won: true), lesson: review, baseReward: 15);
    expect(container.read(playerProvider).completedLessons, 1);
  });
}
