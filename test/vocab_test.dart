import 'dart:math' as math;

import 'package:aybben/course/course.dart';
import 'package:aybben/features/vocab/srs.dart';
import 'package:aybben/features/vocab/study_screen.dart';
import 'package:aybben/features/vocab/study_session.dart';
import 'package:aybben/features/vocab/vocab_hub_screen.dart';
import 'package:aybben/features/vocab/vocab_state.dart';
import 'package:aybben/games/games.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'course_test.dart' show loadCourse;

void main() {
  late Course course;
  final now = DateTime(2026, 9, 23, 12);

  setUpAll(() {
    registerBuiltInGames();
    course = loadCourse();
  });

  group('SRS', () {
    test('right answers stretch the interval: 1 → 3 → ~7.5 → ~19 days', () {
      var p = Srs.review(null, Grade.good, now);
      expect(p.interval, 1);
      expect(p.due, now.add(const Duration(days: 1)));
      expect(p.strength, Strength.familiar);
      p = Srs.review(p, Grade.good, now);
      expect(p.interval, 3);
      p = Srs.review(p, Grade.good, now);
      expect(p.interval, closeTo(7.5, .01));
      expect(p.strength, Strength.learned);
      p = Srs.review(p, Grade.good, now);
      expect(p.interval, greaterThan(18));
      expect(p.reps, 4);
      expect(p.streak, 4);
    });

    test('forgetting sends the word back to a 10-minute step and makes it harder', () {
      var p = Srs.review(Srs.review(null, Grade.good, now), Grade.good, now);
      p = Srs.review(p, Grade.again, now);
      expect(p.interval, 0);
      expect(p.due, now.add(Srs.relearn));
      expect(p.lapses, 1);
      expect(p.streak, 0);
      expect(p.ease, closeTo(Srs.startEase - .2, 1e-9));
      expect(p.strength, Strength.learning);
      expect(p.isDue(now.add(const Duration(minutes: 11))), isTrue);
    });

    test('easy jumps ahead, hard stays short, ease is clamped', () {
      expect(Srs.review(null, Grade.easy, now).interval, 4);
      expect(Srs.review(null, Grade.hard, now).interval, .5);
      var p = Srs.review(null, Grade.good, now);
      for (var i = 0; i < 20; i++) {
        p = Srs.review(p, Grade.again, now);
      }
      expect(p.ease, Srs.minEase);
      expect(p.isHard, isTrue);
      for (var i = 0; i < 30; i++) {
        p = Srs.review(p, Grade.easy, now);
      }
      expect(p.interval, Srs.maxInterval);
      expect(p.strength, Strength.mastered);
    });

    test('wait labels and Russian plurals', () {
      expect(Srs.wait(const Duration(minutes: 10)), '10 мин');
      expect(Srs.wait(const Duration(hours: 12)), '12 ч');
      expect(Srs.wait(const Duration(days: 3)), '3 дн.');
      expect(Srs.wait(const Duration(days: 90)), '3 мес.');
      expect(plural(1, 'слово', 'слова', 'слов'), 'слово');
      expect(plural(3, 'слово', 'слова', 'слов'), 'слова');
      expect(plural(11, 'слово', 'слова', 'слов'), 'слов');
      expect(plural(22, 'слово', 'слова', 'слов'), 'слова');
    });
  });

  group('state', () {
    test('survives a round trip through the Hive map', () {
      final s = VocabState(
        cards: {'հաց': Srs.review(null, Grade.good, now)},
        decks: const [
          UserDeck(
            id: 'my1',
            title: 'Поездка',
            emoji: '✈️',
            items: [VocabItem(hy: 'տոմս', tr: 'toms', ru: 'билет', emoji: '🎫')],
          ),
        ],
        favorites: const {'հաց'},
        dailyNew: 15,
        direction: CardDirection.ru,
      );
      final back = VocabState.fromMap(s.toMap());
      expect(back.cards['հաց']!.interval, 1);
      expect(back.cards['հաց']!.due, s.cards['հաց']!.due);
      expect(back.decks.single.items.single.emoji, '🎫');
      expect(back.favorites, {'հաց'});
      expect(back.dailyNew, 15);
      expect(back.direction, CardDirection.ru);
    });

    test('notifier: reviews, daily counter, practice keeps schedule, decks, import', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(vocabProvider.notifier);
      const w = VocabItem(hy: 'հաց', ru: 'хлеб', emoji: '🍞');

      n.review(w, Grade.good, now: now);
      expect(c.read(vocabProvider).newTodayAt(now), 1);
      expect(c.read(vocabProvider).newLeft(now), 9);

      // Not due yet: drilling it right does not push the review away…
      final before = c.read(vocabProvider).cards['հաց']!;
      n.review(w, Grade.easy, now: now, practice: true);
      expect(c.read(vocabProvider).cards['հաց']!.due, before.due);
      // …but a miss still sends it to relearning.
      n.review(w, Grade.again, now: now, practice: true);
      expect(c.read(vocabProvider).cards['հաց']!.interval, 0);

      final id = n.createDeck('Мой');
      n.addToDeck(id, w);
      n.addToDeck(id, const VocabItem(hy: 'հաց', ru: 'хлебушек'));
      expect(c.read(vocabProvider).deck(id)!.items.single.ru, 'хлебушек');
      n.removeFromDeck(id, 'հաց');
      expect(c.read(vocabProvider).deck(id)!.items, isEmpty);
      n.deleteDeck(id);
      expect(c.read(vocabProvider).decks, isEmpty);

      expect(n.importLearned(['հաց', 'ջուր'], now: now), 1);
      expect(c.read(vocabProvider).cards['ջուր']!.due, now.add(const Duration(days: 1)));
    });
  });

  group('library', () {
    test('every topic with words is a deck; smart decks follow the progress', () {
      final hello = course.unit('greet') ?? course.units.firstWhere((u) => u.words.any((w) => w.hy == 'բարև'));
      final state = VocabState(
        cards: {'բարև': Srs.review(null, Grade.again, now)},
        favorites: const {'բարև'},
        decks: const [
          UserDeck(id: 'my1', title: 'Своё', items: [VocabItem(hy: 'քամի', ru: 'ветер')]),
        ],
      );
      final lib = VocabLibrary(course, state);
      expect(lib.topicDecks.length, course.units.where((u) => u.words.isNotEmpty || u.phrases.isNotEmpty).length);
      expect(lib.deck('u:${hello.id}', now)!.items.map((w) => w.hy), contains('բարև'));
      final later = now.add(const Duration(hours: 1));
      expect(lib.deck(VocabLibrary.dueId, later)!.items.single.hy, 'բարև');
      expect(lib.deck(VocabLibrary.favId, later)!.items.single.hy, 'բարև');
      expect(lib.index['քամի']!.ru, 'ветер');
      expect(lib.search('barev').map((w) => w.hy), contains('բարև'));
      expect(lib.search('ветер').single.hy, 'քամի');
    });
  });

  group('session', () {
    List<VocabItem> deckOf(String unitId) => VocabLibrary(course, const VocabState()).deck('u:$unitId', now)!.items;

    test('"ու" is one tile', () {
      expect(graphemes('ուր'), ['ու', 'ր']);
      expect(graphemes('Ուրախ'), ['Ու', 'ր', 'ա', 'խ']);
      expect(canBuild(const VocabItem(hy: 'հաց', ru: 'хлеб')), isTrue);
      expect(canBuild(const VocabItem(hy: 'Շնորհակալ եմ', ru: 'спасибо')), isFalse);
    });

    test('new words: at most the daily limit, in chunks of three — see them, then test them', () {
      final items = deckOf('food');
      final s = StudySession.plan(
        items: items,
        progress: const {},
        pool: course.allWords,
        now: now,
        newLimit: 5,
        random: math.Random(1),
      );
      expect(s.newWords.length, 5);
      final kinds = s.queue.map((e) => e.kind).toList();
      expect(kinds.take(3), everyElement(ExerciseKind.intro));
      expect(kinds.skip(3).take(3), everyElement(isNot(ExerciseKind.intro)));
      expect(kinds.where((k) => k == ExerciseKind.intro).length, 5);
      // New words start with recognition, not production.
      expect(
        s.queue.where((e) => e.graded).map((e) => e.kind),
        everyElement(anyOf(ExerciseKind.picture, ExerciseKind.choice)),
      );
    });

    test('due words come first, not-due ones wait; practice drills the weakest', () {
      final items = deckOf('food');
      final progress = {
        items[0].hy: Srs.review(null, Grade.again, now.subtract(const Duration(hours: 1))),
        items[1].hy: Srs.review(Srs.review(null, Grade.good, now), Grade.good, now),
      };
      final s = StudySession.plan(items: items, progress: progress, pool: course.allWords, now: now, newLimit: 0);
      expect(s.queue.map((e) => e.item.hy).toSet(), {items[0].hy});

      final drill = StudySession.plan(
        items: items,
        progress: progress,
        pool: course.allWords,
        now: now,
        practice: true,
      );
      expect(drill.practice, isTrue);
      expect(drill.newWords, isEmpty);
      expect(drill.queue.map((e) => e.item.hy).toSet(), {items[0].hy, items[1].hy});
      final weakest = StudySession.plan(
        items: items,
        progress: progress,
        pool: course.allWords,
        now: now,
        practice: true,
        size: 1,
      );
      expect(weakest.queue.single.item.hy, items[0].hy);
    });

    test('a miss comes back a few cards later as an easier task; "уже знаю" skips the drills', () {
      final items = deckOf('food');
      final s = StudySession.plan(
        items: items,
        progress: const {},
        pool: course.allWords,
        now: now,
        newLimit: 6,
        random: math.Random(2),
      );
      s.skipKnown(); // first intro
      final skipped = s.queue[0].item.hy;
      expect(s.queue.where((e) => e.item.hy == skipped).length, 1);
      s.answer(true);
      s.answer(true); // intros 2 and 3
      final missed = s.current!;
      expect(missed.graded, isTrue);
      final len = s.queue.length;
      s.answer(false);
      expect(s.queue.length, len + 1);
      final retry = s.queue.firstWhere((e) => e.retry);
      expect(retry.item.hy, missed.item.hy);
      expect(retry.kind, anyOf(ExerciseKind.picture, ExerciseKind.choice));
      expect(s.queue.indexOf(retry) - s.pos, lessThanOrEqualTo(3));
      expect(s.firstTry[missed.item.hy], isFalse);
    });

    test('every exercise over every topic has exactly one right answer', () {
      final lib = VocabLibrary(course, const VocabState());
      for (final deck in lib.topicDecks) {
        for (final mode in StudyMode.values) {
          // Fake progress so all strengths (and so all exercise kinds) show up.
          final progress = <String, CardProgress>{};
          for (final (i, w) in deck.items.indexed) {
            var p = Srs.review(null, Grade.good, now.subtract(const Duration(days: 400)));
            for (var k = 0; k < i % 5; k++) {
              p = Srs.review(p, Grade.good, now.subtract(const Duration(days: 400)));
            }
            progress[w.hy] = p;
          }
          final s = StudySession.plan(
            items: deck.items,
            progress: progress,
            pool: lib.allItems,
            now: now,
            mode: mode,
            size: 100,
            random: math.Random(deck.id.hashCode),
          );
          expect(s.queue.length, deck.items.length, reason: deck.id);
          for (final e in s.queue) {
            switch (e.kind) {
              case ExerciseKind.choice || ExerciseKind.reverse || ExerciseKind.picture || ExerciseKind.listen:
                expect(e.options.length, 4, reason: '${deck.id} ${e.item.hy}');
                expect(e.options.where((o) => o.hy == e.item.hy).length, 1);
                expect(e.options.map((o) => o.ru).toSet().length, 4, reason: '${deck.id} ${e.item.hy}');
                expect(e.options.map((o) => o.hy).toSet().length, 4);
                if (e.kind == ExerciseKind.picture) {
                  expect(e.options.map((o) => o.emoji).toSet().length, 4, reason: '${deck.id} ${e.item.hy}');
                }
              case ExerciseKind.build:
                final tiles = [...e.tiles];
                for (final g in e.answer) {
                  expect(tiles.remove(g), isTrue, reason: '${e.item.hy}: $g');
                }
              case ExerciseKind.flip || ExerciseKind.intro:
                break;
            }
          }
        }
      }
    });
  });

  group('screens', () {
    setUp(rootBundle.clear);

    void phone(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }

    testWidgets('a whole study session: intro cards, quizzes, a mistake, the summary', (tester) async {
      phone(tester);
      final c = ProviderContainer(overrides: [courseProvider.overrideWith((ref) => course)]);
      addTearDown(c.dispose);
      await c.read(courseProvider.future);
      final lib = c.read(vocabLibraryProvider)!;
      final deck = lib.deck('u:food', DateTime.now())!;
      final session = StudySession.plan(
        items: deck.items,
        progress: const {},
        pool: lib.allItems,
        now: DateTime.now(),
        newLimit: 4,
        random: math.Random(3),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(home: StudyScreen(session: session, title: deck.title)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      var mistakeMade = false;
      for (var guard = 0; !session.isDone && guard < 40; guard++) {
        final ex = session.current!;
        switch (ex.kind) {
          case ExerciseKind.intro:
            expect(find.text(ex.item.hy), findsWidgets);
            await tester.tap(find.text('ЗАПОМНИЛ'));
          case ExerciseKind.flip:
            await tester.tap(find.text('ПОКАЗАТЬ ОТВЕТ'));
            await tester.pump(const Duration(milliseconds: 500));
            await tester.tap(find.text('Помню'));
          case ExerciseKind.choice || ExerciseKind.reverse:
            String label(VocabItem o) => ex.kind == ExerciseKind.reverse ? o.hy : o.ru;
            if (!mistakeMade) {
              mistakeMade = true;
              await tester.tap(find.text(label(ex.options.firstWhere((o) => o.hy != ex.item.hy))).last);
              await tester.pump(const Duration(milliseconds: 300));
              await tester.tap(find.text('ДАЛЬШЕ'));
            } else {
              await tester.tap(find.text(label(ex.item)).last);
              await tester.pump(const Duration(milliseconds: 800));
            }
          case ExerciseKind.picture:
            // Picture options have no caption before the answer: pick the right one by its position.
            final i = ex.options.indexWhere((o) => o.hy == ex.item.hy);
            final cards = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PictureOption');
            await tester.tap(cards.at(i));
            await tester.pump(const Duration(milliseconds: 800));
          case ExerciseKind.build || ExerciseKind.listen:
            fail('no build or listening tasks for new words');
        }
        // Let the page switcher finish its cross-fade and drop the old page.
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      expect(session.isDone, isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Сессия завершена!'), findsOneWidget);
      final s = c.read(vocabProvider);
      expect(s.cards.length, 4);
      expect(s.newTodayAt(DateTime.now()), 4);
      if (mistakeMade) expect(session.accuracy, lessThan(1));

      await tester.tap(find.text('ГОТОВО'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('hub: summary, topics by section, my dictionaries, search', (tester) async {
      phone(tester);
      final c = ProviderContainer(overrides: [courseProvider.overrideWith((ref) => course)]);
      addTearDown(c.dispose);
      await c.read(courseProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const MaterialApp(home: VocabHubScreen())),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Словарь'), findsOneWidget);
      expect(find.text('к повторению'), findsOneWidget);
      expect(find.textContaining('НОВЫЕ СЛОВА'), findsOneWidget);
      expect(find.text('Темы'), findsOneWidget);

      await tester.tap(find.text('Мои словари'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Избранное'), findsOneWidget);
      expect(find.text('Трудные слова'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Создать свой словарь'),
        300,
        scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
      );
      expect(find.text('Создать свой словарь'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'хлеб');
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('հաց'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
