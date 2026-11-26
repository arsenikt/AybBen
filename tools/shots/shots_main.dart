// Скриншоты для сайта: настоящие экраны игры на двух языках, без ручных кликов.
//
//   flutter run -d windows --release -t tools/shots/shots_main.dart --dart-define=OUT=C:\путь\к\папке
//
// Сохранения игрока не трогает: Hive работает во временной папке.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aybben/app.dart';
import 'package:aybben/core/assets/asset_registry.dart';
import 'package:aybben/core/l10n/l10n.dart';
import 'package:aybben/course/course.dart';
import 'package:aybben/features/feed/feed_screen.dart';
import 'package:aybben/features/meta/daily_challenge.dart';
import 'package:aybben/features/meta/player_state.dart';
import 'package:aybben/features/path/path_screen.dart';
import 'package:aybben/features/path/unit_screen.dart';
import 'package:aybben/features/progress/progress_screen.dart';
import 'package:aybben/features/vocab/deck_screen.dart';
import 'package:aybben/features/vocab/vocab_hub_screen.dart';
import 'package:aybben/features/vocab/vocab_state.dart';
import 'package:aybben/games/games.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

const _out = String.fromEnvironment('OUT', defaultValue: 'build/shots');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('aybben_shots').path);
  final player = await Hive.openBox(kPlayerBox);
  await Hive.openBox(kVocabBox);
  await AssetRegistry.init();
  registerBuiltInGames();
  Directory(_out).createSync(recursive: true);

  // A player a couple of weeks in, so the screens have something to show.
  final now = DateTime.now();
  await player.put(
    'state',
    PlayerState(
      coins: 1240,
      xp: 860,
      wins: 34,
      bestCombo: 14,
      streak: 9,
      bestStreak: 12,
      lastActive: DailyChallenge.dateKey(now),
      activity: {
        for (final (i, xp) in [60, 95, 40, 130, 75, 110, 85].indexed)
          DailyChallenge.dateKey(now.subtract(Duration(days: 6 - i))): xp,
      },
      lessonStars: {
        for (final u in ['abc1', 'abc2'])
          for (final k in ['letters', 'sound', 'letterPairs', 'name', 'read', 'listen', 'mixed', 'spell', 'boss'])
            '$u.$k': 3,
        for (final k in ['learn', 'quizRu', 'learn2', 'quizRu2', 'pairs']) 'greet.$k': k == 'pairs' ? 2 : 3,
      },
      currentUnit: 'greet',
      memes: const ['hogid_utem', 'akhpers', 'anush_lini', 'tsavd_tanem'],
      autoSpeak: false,
      sound: false,
    ).toMap(),
  );

  final boundary = GlobalKey();
  final container = ProviderContainer();
  runApp(
    UncontrolledProviderScope(container: container, child: RepaintBoundary(key: boundary, child: const AybBenApp())),
  );

  Future<void> wait([int ms = 2500]) => Future<void>.delayed(Duration(milliseconds: ms));

  NavigatorState navigator() {
    NavigatorState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is NavigatorState) {
        found = e.state as NavigatorState;
        return;
      }
      e.visitChildren(visit);
    }

    boundary.currentContext!.visitChildElements(visit);
    return found!;
  }

  Future<void> shot(String name) async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    stdout.writeln('shot $name ${image.width}x${image.height}');
  }

  for (final lang in [LanguagePref.en, LanguagePref.ru]) {
    container.read(playerProvider.notifier).setLanguage(lang);
    await wait();
    await container.read(courseProvider.future);
    final screens = <String, Widget?>{
      'home': null,
      'feed': const FeedScreen(),
      'path': const PathScreen(),
      'unit': const UnitScreen(unitId: 'greet'),
      'vocab': const VocabHubScreen(),
      'deck': const DeckScreen(deckId: 'u:food'),
      'progress': const ProgressScreen(),
    };
    for (final MapEntry(:key, :value) in screens.entries) {
      if (value != null) navigator().push(MaterialPageRoute<void>(builder: (_) => value));
      await wait();
      await shot('${L10n.lang.name}_$key');
      if (value != null) navigator().pop();
      await wait(800);
    }
  }
  exit(0);
}
