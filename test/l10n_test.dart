import 'dart:convert';
import 'dart:io';

import 'package:aybben/app.dart';
import 'package:aybben/core/l10n/l10n.dart';
import 'package:aybben/course/course.dart';
import 'package:aybben/course/lesson_generator.dart';
import 'package:aybben/data/armenian_alphabet.dart';
import 'package:aybben/data/memes.dart';
import 'package:aybben/engine/mini_game_registry.dart';
import 'package:aybben/features/meta/player_state.dart';
import 'package:aybben/features/vocab/vocab_state.dart';
import 'package:aybben/games/games.dart';
import 'package:aybben/games/yerevan_reaction/yerevan_reaction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'course_test.dart' show loadCourse;

final _cyrillic = RegExp('[А-Яа-яЁё]');

void main() {
  setUpAll(registerBuiltInGames);
  tearDown(() => L10n.lang = LearnerLang.ru);

  test('the device language decides, the setting overrides it', () {
    expect(detectLang(const [Locale('ru', 'RU')]), LearnerLang.ru);
    expect(detectLang(const [Locale('kk')]), LearnerLang.ru);
    expect(detectLang(const [Locale('en', 'US'), Locale('ru')]), LearnerLang.en);
    expect(detectLang(const [Locale('de')]), LearnerLang.en);
    expect(detectLang(const []), LearnerLang.en);
    expect(LanguagePref.ru.resolve(const [Locale('en')]), LearnerLang.ru);
    expect(LanguagePref.en.resolve(const [Locale('ru')]), LearnerLang.en);
    expect(LanguagePref.system.resolve(const [Locale('ru')]), LearnerLang.ru);
  });

  test('the language setting is saved with the player', () {
    const s = PlayerState(language: LanguagePref.en);
    expect(PlayerState.fromMap(s.toMap()).language, LanguagePref.en);
    expect(PlayerState.fromMap(const {}).language, LanguagePref.system);
  });

  test('every Russian string in the content has an English one', () {
    final missing = <String>[];
    void walk(Object? node, String at) {
      if (node is List) {
        for (final v in node) {
          walk(v, at);
        }
      } else if (node is Map) {
        for (final MapEntry(:key as String, :value) in node.entries) {
          if (key == 'en' || key.endsWith('_en')) continue;
          final russian =
              value is String
                  ? _cyrillic.hasMatch(value)
                  : value is List && value.any((v) => v is String && _cyrillic.hasMatch(v));
          if (!russian) {
            walk(value, '$at.$key');
            continue;
          }
          final en = node[key == 'ru' ? 'en' : '${key}_en'];
          if (en == null || (en is List && en.length != (value as List).length)) missing.add('$at.$key: $value');
        }
      }
    }

    for (final f in Directory('assets/data').listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('.json')) walk(jsonDecode(f.readAsStringSync()), f.path);
    }
    expect(missing, isEmpty);
  });

  test('the English course has no Russian left and one right answer per question', () {
    L10n.lang = LearnerLang.en;
    final course = loadCourse();
    final problems = <String>[];
    void check(String where, Object? value) {
      // The other language's translation travels along for saved dictionaries.
      final text = jsonEncode(value).replaceAll(RegExp('"otherRu":"[^"]*"'), '');
      if (_cyrillic.hasMatch(text)) problems.add('$where: $text');
    }

    for (final s in course.sections) {
      check(s.id, [s.title, s.subtitle, s.hostName]);
    }
    for (final u in course.units) {
      check(u.id, [u.title, u.subtitle, u.hostName, u.notes]);
      for (final l in [...u.lessons, for (var i = 0; i < 9; i++) course.generator.review(u, i)]) {
        check(l.id, l.title);
        for (var seed = 0; seed < 6; seed++) {
          final ctx = LessonContext(seed: seed, hints: seed.isEven);
          check(l.id, l.json(ctx));
          final level = l.build(ctx);
          if (level is! ReactionLevel) continue;
          for (final b in level.beats.whereType<ChoiceBeat>()) {
            expect(b.options.where((o) => o.ok), hasLength(1), reason: '${l.id}: ${b.prompt}');
            final texts = b.options.map((o) => o.text.toLowerCase()).toList();
            expect(texts.toSet().length, texts.length, reason: '${l.id}: duplicate options $texts in ${b.prompt}');
          }
        }
      }
    }
    for (final l in armenianAlphabet) {
      check(l.upper, [l.name, l.sound]);
    }
    expect({for (final l in armenianAlphabet) l.sound}.length, armenianAlphabet.length);
    for (final m in memeCatalog) {
      check(m.id, [m.literal, m.meaning, m.shareText]);
    }
    for (final g in MiniGameRegistry.all) {
      check(g.type, g.displayName);
    }
    expect(problems.take(10).toList(), isEmpty);
  });

  test('a saved course word follows the language, own translations stay', () {
    L10n.lang = LearnerLang.ru;
    final bread = loadCourse().unit('food')!.words.first;
    L10n.lang = LearnerLang.en;
    final course = loadCourse();
    final state = VocabState(
      decks: [
        UserDeck(
          id: 'my1',
          title: 'x',
          items: [
            VocabItem(hy: bread.hy, ru: bread.ru),
            const VocabItem(hy: 'ջուր', ru: 'моя водичка'),
          ],
        ),
      ],
    );
    final items = VocabLibrary(course, state).userDecks.single.items;
    expect(items.first.ru, 'bread');
    expect(items.last.ru, 'моя водичка');
  });

  testWidgets('an English phone gets English screens, and the setting switches to Russian', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    rootBundle.clear();

    Future<void> load() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> step() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> back() async {
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await step();
    }

    await tester.pumpWidget(const ProviderScope(child: AybBenApp()));
    await load();
    expect(find.text('CURRENT TOPIC'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);

    await tester.tap(find.text('Learning path'));
    await load();
    await tester.tap(find.text('First steps'));
    await step();
    await tester.tap(find.text('Hello!'));
    await step();
    await tester.tap(find.text('Words'));
    await step();
    await tester.tap(find.text('Cheat sheet'));
    await step();
    await back();
    await tester.tap(find.text('Level 1 · Newbie'));
    await step();
    expect(find.text('My progress'), findsOneWidget);
    await tester.pageBack();
    await step();
    await back();

    await tester.tap(find.text('Dictionary'));
    await load();
    await back();

    await tester.tap(find.byIcon(Icons.settings_rounded));
    await step();
    await tester.tap(find.text('Русский'));
    await load();
    expect(find.text('ТЕКУЩАЯ ТЕМА'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
