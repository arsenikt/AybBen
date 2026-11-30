import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:aybben/core/audio/voice.dart';
import 'package:aybben/core/l10n/l10n.dart';
import 'package:aybben/features/meta/player_state.dart';
import 'package:aybben/features/theater/theater_screen.dart';
import 'package:aybben/games/games.dart';
import 'package:aybben/games/theater/theater_game.dart';
import 'package:aybben/theater/play.dart';
import 'package:aybben/theater/play_player.dart';
import 'package:aybben/theater/reel.dart';
import 'package:aybben/theater/stage_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

TheaterData _load() =>
    TheaterData.fromJson(jsonDecode(File(TheaterData.path).readAsStringSync()) as Map<String, dynamic>);

final _cyrillic = RegExp('[А-Яа-яЁё]');

void main() {
  setUpAll(registerBuiltInGames);
  setUp(() => TheaterData.instance = _load());
  tearDown(() {
    L10n.lang = LearnerLang.ru;
    TheaterData.instance = null;
  });

  test('the river has twelve places, each taken once', () {
    final data = TheaterData.instance!;
    final numbers = [...data.plays.map((p) => p.number), ...data.upcoming.map((p) => p.number)]..sort();
    expect(numbers, List.generate(12, (i) => i + 1));
    expect(data.plays.map((p) => p.id).toSet().length, data.plays.length);
  });

  test('every picture a play shows exists', () {
    for (final p in TheaterData.instance!.plays) {
      for (final key in {...p.images, p.poster!}) {
        expect(File('assets/$key.webp').existsSync(), isTrue, reason: '${p.id}: $key');
      }
    }
  });

  test('every word of a play is on stage and voiced', () {
    for (final p in TheaterData.instance!.plays) {
      final staged = {
        for (final b in p.beats)
          for (final l in b.layers)
            if (l.word != null) l.word!.hy,
      };
      for (final w in p.words) {
        expect(staged, contains(w.hy), reason: p.id);
        final name = VoiceService.hashOf(VoiceService.keyOf(w.hy));
        expect(
          File('assets/voice/f/$name.mp3').existsSync() || File('assets/voice/m/$name.mp3').existsSync(),
          isTrue,
          reason: w.hy,
        );
      }
    }
  });

  test('every bet has one right answer and the English text is complete', () {
    L10n.lang = LearnerLang.en;
    for (final p in TheaterData.instance!.plays) {
      final texts = <String>[p.title.text, p.era.text, p.tagline.text, p.summary.text];
      for (final b in p.beats) {
        texts.addAll([b.top.text, b.bottom.text, b.note.text, b.question.text, b.vo.text]);
        if (!b.appOnly) expect(b.vo.text, isNotEmpty, reason: '${p.id}: narration for the reel');
        if (b.isChoice) {
          expect(b.choices.where((c) => c.ok).length, 1, reason: p.id);
          for (final c in b.choices) {
            texts.addAll([c.label.text, c.react.text]);
          }
        }
      }
      for (final c in p.checks) {
        texts.addAll([c.q.text, ...c.options]);
        expect(c.a, inInclusiveRange(0, c.options.length - 1));
      }
      texts.addAll(p.words.map((w) => w.meaning.text));
      for (final t in texts) {
        expect(_cyrillic.hasMatch(t), isFalse, reason: '${p.id}: $t');
      }
    }
  });

  test('every quiz question has distinct options and exactly one right', () {
    for (final lang in LearnerLang.values) {
      L10n.lang = lang;
      for (final p in TheaterData.instance!.plays) {
        for (var seed = 0; seed < 20; seed++) {
          final beats = theaterCheckBeats(p, Random(seed));
          expect(beats.length, p.checks.length + p.words.length);
          for (final b in beats) {
            final options = (b['options'] as List).cast<Map<String, dynamic>>();
            expect(options.map((o) => o['text']).toSet().length, options.length, reason: '${b['prompt']}');
            expect(options.where((o) => o['ok'] == true).length, 1, reason: '${b['prompt']}');
          }
        }
      }
    }
  });

  test('app-only beats stay out of the reel', () {
    for (final p in TheaterData.instance!.plays) {
      expect(reelBeats(p).length, lessThan(p.beats.length));
      expect(reelBeats(p).any((b) => b.appOnly), isFalse);
    }
  });

  for (final lang in LearnerLang.values) {
    testWidgets('every scene lays out on a small phone and in a reel frame (${lang.name})', (tester) async {
      L10n.lang = lang;
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final p in TheaterData.instance!.plays) {
        for (final b in p.beats) {
          for (final child in [StageView(beat: b, t: b.dur), ReelFrame(beat: b, t: 9, dur: 9)]) {
            await tester.pumpWidget(MaterialApp(home: child));
            expect(tester.takeException(), isNull, reason: p.id);
          }
        }
      }
    });
  }

  testWidgets('a play runs to the end, bets included', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final play = TheaterData.instance!.byId('mashtots')!;
    var finished = false;
    await tester.pumpWidget(MaterialApp(home: PlayPlayer(play: play, onFinished: () => finished = true)));
    for (var i = 0; i < 700 && !finished; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      final bet = find.byType(ChoiceCard);
      if (bet.evaluate().isNotEmpty) {
        await tester.tap(bet.at(1));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(ChoiceCard), findsNothing);
        await tester.tapAt(const Offset(200, 120)); // «нажмите, чтобы продолжить»
        await tester.pump(const Duration(milliseconds: 200));
      }
    }
    expect(finished, isTrue);
  });

  testWidgets('the river opens a play', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: TheaterScreen())));
    expect(find.text('Театр языка'), findsOneWidget);
    await tester.tap(find.text('Язык, который приняли за персидский'));
    await tester.pumpAndSettle();
    expect(find.text('Смотреть спектакль'), findsOneWidget);
    expect(theaterLessonId('persian'), 'theater.persian');
  });
}
