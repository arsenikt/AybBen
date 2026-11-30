import 'dart:convert';
import 'dart:io';

import 'package:aybben/core/backup/backup.dart';
import 'package:aybben/core/backup/backup_screen.dart';
import 'package:aybben/core/update/app_update.dart';
import 'package:aybben/course/course.dart';
import 'package:aybben/features/meta/player_state.dart';
import 'package:aybben/features/vocab/srs.dart';
import 'package:aybben/features/vocab/vocab_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const player = PlayerState(
    coins: 120,
    xp: 340,
    lessonStars: {'abc1.learn': 3, 'food.pairs': 2},
    activity: {'2026-11-30': 40},
    memes: ['m1'],
    streak: 4,
    calmMode: true,
    themeMode: ThemeMode.dark,
    skippedUpdateVersion: 'v9.9.9',
  );
  final vocab = VocabState(
    cards: {'բարև': CardProgress(interval: 3, due: DateTime(2026, 12, 3), ease: 2, reps: 2, streak: 2)},
    decks: const [
      UserDeck(id: 'my1', title: 'Мои "слова"', items: [VocabItem(hy: 'տուն', tr: 'tun', ru: 'дом')]),
    ],
    favorites: const {'բարև'},
    dailyNew: 5,
  );
  final backup = Backup(created: DateTime(2026, 11, 30, 12), player: player, vocab: vocab);

  List<int> bytes(String s) => utf8.encode(s);

  test('a file brings back everything except the skipped update', () {
    final read = Backup.decode(bytes(backup.encode()));
    expect(read.created, backup.created);
    expect(read.player.toMap(), player.toMap()..['skippedUpdateVersion'] = '');
    expect(read.vocab.toMap(), vocab.toMap());
  });

  test('foreign, cut, edited and newer files are refused', () {
    final good = backup.encode();
    final newer = jsonEncode((jsonDecode(good) as Map)..['version'] = kBackupVersion + 1);
    for (final bad in [
      bytes('hello'),
      bytes('{"a":1}'),
      <int>[0xff, 0xfe, 0x00],
      bytes(good.substring(0, good.length - 10)),
      bytes(good.replaceFirst('"xp":340', '"xp":999999')),
      bytes(newer),
      List<int>.filled(kBackupMaxBytes + 1, 32),
    ]) {
      expect(() => Backup.decode(bad), throwsA(isA<BackupException>()));
    }
  });

  test('reminder: only for unsaved progress, at most every two weeks', () {
    final now = DateTime(2026, 11, 30);
    bool due({PlayerState p = player, DateTime? savedAt, String? mark, DateTime? snoozed}) =>
        backupDue(player: p, vocab: const VocabState(), now: now, savedAt: savedAt, savedMark: mark, snoozedAt: snoozed);
    expect(due(), isTrue);
    expect(due(p: const PlayerState()), isFalse);
    expect(due(savedAt: now.subtract(const Duration(days: 3)), mark: 'old'), isFalse);
    expect(due(savedAt: now.subtract(const Duration(days: 15)), mark: 'old'), isTrue);
    expect(due(savedAt: now.subtract(const Duration(days: 15)), mark: progressMark(player, const VocabState())), isFalse);
    expect(due(snoozed: now.subtract(const Duration(days: 1))), isFalse);
  });

  test('only Android installs older than the new signature need a reinstall', () {
    AppVersion v(String s) => AppVersion.tryParse(s)!;
    expect(needsReinstall(v('1.0.3'), v('1.0.4'), TargetPlatform.android), isTrue);
    expect(needsReinstall(v('1.0.3'), v('1.1.0'), TargetPlatform.android), isTrue);
    expect(needsReinstall(v('1.0.2'), v('1.0.3'), TargetPlatform.android), isFalse);
    expect(needsReinstall(v('1.0.4'), v('1.0.5'), TargetPlatform.android), isFalse);
    expect(needsReinstall(v('1.0.3'), v('1.0.4'), TargetPlatform.windows), isFalse);
  });

  test('restore replaces the saved state and can be undone', () async {
    final dir = await Directory.systemTemp.createTemp('aybben_backup');
    Hive.init(dir.path);
    await Hive.openBox(kPlayerBox);
    await Hive.openBox(kVocabBox);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final service = container.read(backupProvider);

    expect(await service.takeWelcome(), isTrue);
    expect(await service.takeWelcome(), isFalse);
    container.read(playerProvider.notifier).setSkippedUpdateVersion('v1.0.9');

    await service.restore(Backup.decode(bytes(backup.encode())));
    expect(container.read(playerProvider).xp, 340);
    expect(container.read(playerProvider).skippedUpdateVersion, 'v1.0.9');
    expect(container.read(vocabProvider).favorites, {'բարև'});
    // Written to disk, not only held in memory.
    expect((Hive.box(kPlayerBox).get('state') as Map)['xp'], 340);
    expect(Hive.box(kVocabBox).get('state'), isNotNull);

    expect(service.reminderDue(), isTrue);
    await service.markSaved(service.current());
    expect(service.reminderDue(), isFalse);

    expect(service.canUndo, isTrue);
    await service.undo();
    expect(container.read(playerProvider).xp, 0);
    expect(container.read(vocabProvider).cards, isEmpty);
    expect(service.canUndo, isFalse);
  });
}
