import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../features/meta/player_state.dart';
import '../../features/vocab/vocab_state.dart';
import '../l10n/l10n.dart';

const kBackupFormat = 'aybben-backup';
const kBackupVersion = 1;
const kBackupExtension = 'aybben';

/// A real backup is tens of kilobytes; anything bigger is not ours.
const kBackupMaxBytes = 5 * 1024 * 1024;

/// How often the player is reminded to save a fresh copy.
const kBackupReminderEvery = Duration(days: 14);

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Everything the player would lose by deleting the app.
class Backup {
  const Backup({required this.created, required this.player, required this.vocab});

  final DateTime created;
  final PlayerState player;
  final VocabState vocab;

  /// The text of a backup file.
  String encode() {
    // The skipped update belongs to this install, not to the player.
    final data = {'player': player.toMap()..remove('skippedUpdateVersion'), 'vocab': vocab.toMap()};
    return jsonEncode({
      'format': kBackupFormat,
      'version': kBackupVersion,
      'created': created.toUtc().toIso8601String(),
      'checksum': _checksum(jsonEncode(data)),
      'data': data,
    });
  }

  static Backup decode(List<int> bytes) {
    final damaged = BackupException(tr('Файл повреждён и не может быть восстановлен', 'The file is damaged and cannot be restored'));
    final foreign = BackupException(tr('Это не резервная копия AybBen', 'This is not an AybBen backup'));
    if (bytes.length > kBackupMaxBytes) throw foreign;

    final Object? root;
    try {
      root = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw foreign;
    }
    if (root is! Map || root['format'] != kBackupFormat) throw foreign;
    final version = root['version'];
    if (version is! int || version < 1) throw damaged;
    if (version > kBackupVersion) {
      throw BackupException(
        tr('Копия сделана в более новой версии AybBen. Сначала обновите приложение.', 'This backup comes from a newer AybBen. Update the app first.'),
      );
    }
    final data = root['data'];
    if (data is! Map || data['player'] is! Map || data['vocab'] is! Map) throw damaged;
    if (root['checksum'] != _checksum(jsonEncode(data))) throw damaged;
    try {
      return Backup(
        created: DateTime.parse(root['created'] as String).toLocal(),
        player: PlayerState.fromMap(data['player'] as Map),
        vocab: VocabState.fromMap(data['vocab'] as Map),
      );
    } catch (_) {
      // Wrong types inside an otherwise well-formed file.
      throw damaged;
    }
  }

  /// FNV-1a: catches a cut or hand-edited file. It is not a signature.
  static String _checksum(String text) {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(text)) {
      h = ((h ^ b) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  static String fileName(DateTime now) {
    String two(int n) => '$n'.padLeft(2, '0');
    return 'AybBen-backup-${now.year}-${two(now.month)}-${two(now.day)}.$kBackupExtension';
  }
}

/// Anything worth saving: a fresh install has none of it.
bool hasProgress(PlayerState p, VocabState v) =>
    p.xp > 0 || p.completedLessons > 0 || v.cards.isNotEmpty || v.decks.isNotEmpty || v.favorites.isNotEmpty;

/// Changes whenever the player does something a backup should keep.
String progressMark(PlayerState p, VocabState v) =>
    '${p.xp}:${p.completedLessons}:${v.cards.length}:${v.favorites.length}:${v.decks.fold(0, (a, d) => a + 1 + d.items.length)}';

bool backupDue({
  required PlayerState player,
  required VocabState vocab,
  required DateTime now,
  DateTime? savedAt,
  String? savedMark,
  DateTime? snoozedAt,
}) {
  if (!hasProgress(player, vocab) || savedMark == progressMark(player, vocab)) return false;
  bool recent(DateTime? t) => t != null && now.difference(t) < kBackupReminderEvery;
  return !recent(savedAt) && !recent(snoozedAt);
}

final backupProvider = Provider<BackupService>(BackupService.new);

/// Reads and replaces the saved state, and remembers when a copy was made.
class BackupService {
  BackupService(this._ref);

  final Ref _ref;

  static const _undoKey = 'backupUndo';
  static const _savedAtKey = 'backupSavedAt';
  static const _markKey = 'backupMark';
  static const _snoozedKey = 'backupSnoozedAt';
  static const _welcomedKey = 'backupWelcomed';

  Box? get _box => Hive.isBoxOpen(kPlayerBox) ? Hive.box(kPlayerBox) : null;

  Backup current({DateTime? now}) =>
      Backup(created: now ?? DateTime.now(), player: _ref.read(playerProvider), vocab: _ref.read(vocabProvider));

  DateTime? _date(String key) {
    final ms = _box?.get(key) as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  DateTime? get savedAt => _date(_savedAtKey);

  /// Records that [backup] reached a file chosen by the player.
  Future<void> markSaved(Backup backup) async {
    await _box?.put(_savedAtKey, backup.created.millisecondsSinceEpoch);
    await _box?.put(_markKey, progressMark(backup.player, backup.vocab));
  }

  bool reminderDue({DateTime? now}) =>
      _box != null &&
      backupDue(
        player: _ref.read(playerProvider),
        vocab: _ref.read(vocabProvider),
        now: now ?? DateTime.now(),
        savedAt: savedAt,
        savedMark: _box?.get(_markKey) as String?,
        snoozedAt: _date(_snoozedKey),
      );

  Future<void> snooze() async => _box?.put(_snoozedKey, DateTime.now().millisecondsSinceEpoch);

  /// True once, on an install with nothing saved yet: time to offer a restore.
  Future<bool> takeWelcome() async {
    final box = _box;
    if (box == null || box.get(_welcomedKey) == true) return false;
    await box.put(_welcomedKey, true);
    return !hasProgress(_ref.read(playerProvider), _ref.read(vocabProvider));
  }

  bool get canUndo => _box?.get(_undoKey) is String;

  /// Replaces everything with [backup], keeping the replaced state for [undo].
  Future<void> restore(Backup backup) async {
    await _box?.put(_undoKey, current().encode());
    _apply(backup);
  }

  Future<void> undo() async {
    final saved = _box?.get(_undoKey) as String?;
    if (saved == null) return;
    final backup = Backup.decode(utf8.encode(saved));
    await _box?.delete(_undoKey);
    _apply(backup);
  }

  void _apply(Backup backup) {
    // Words first: the home screen adds learned words as soon as the lessons change.
    _ref.read(vocabProvider.notifier).restore(backup.vocab);
    _ref.read(playerProvider.notifier).restore(backup.player);
  }
}
