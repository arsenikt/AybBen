import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/meta/player_state.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../update/app_update.dart';
import '../widgets/routes.dart';
import 'backup.dart';

/// The first release signed with the permanent Android key. Older installs
/// cannot be updated in place: they have to be removed and installed again.
const kNewSignatureVersion = AppVersion(major: 1, minor: 0, patch: 4);

bool needsReinstall(AppVersion current, AppVersion? target, TargetPlatform platform) =>
    platform == TargetPlatform.android && target != null && current < kNewSignatureVersion && target >= kNewSignatureVersion;

String reinstallApkUrl(GitHubRelease release) =>
    release.assetForPlatform(TargetPlatform.android)?.downloadUrl ?? release.htmlUrl;

Future<void> openBackupScreen(NavigatorState navigator, {GitHubRelease? reinstall}) =>
    navigator.push(fadeRoute(BackupScreen(reinstall: reinstall)));

String _date(DateTime d) {
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

/// Save the progress to a file and bring it back.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key, this.reinstall});

  /// Set when this release can only be installed after removing the app.
  final GitHubRelease? reinstall;

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  bool _savedNow = false;

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on BackupException catch (e) {
      _say(e.message);
    } catch (_) {
      _say(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() => _run(() async {
    final service = ref.read(backupProvider);
    final backup = service.current();
    final path = await FilePicker.saveFile(
      dialogTitle: tr('Сохранить резервную копию', 'Save a backup'),
      fileName: Backup.fileName(backup.created),
      bytes: Uint8List.fromList(utf8.encode(backup.encode())),
    );
    if (path == null) return;
    await service.markSaved(backup);
    _savedNow = true;
    _say(tr('Копия сохранена', 'Backup saved'));
  }, tr('Не удалось сохранить файл', 'Could not save the file'));

  Future<void> _restore() => _run(() async {
    final picked = await FilePicker.pickFiles(dialogTitle: tr('Выберите резервную копию', 'Choose a backup'), withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.size > kBackupMaxBytes || file.bytes == null) {
      throw BackupException(tr('Это не резервная копия AybBen', 'This is not an AybBen backup'));
    }
    final backup = Backup.decode(file.bytes!);
    if (!mounted || !await _confirm(backup) || !mounted) return;
    final service = ref.read(backupProvider);
    final done = tr('Прогресс восстановлен', 'Progress restored');
    final messenger = ScaffoldMessenger.of(context);
    await service.restore(backup);
    messenger.showSnackBar(SnackBar(content: Text(done)));
  }, tr('Не удалось прочитать файл', 'Could not read the file'));

  Future<bool> _confirm(Backup b) async {
    final now = ref.read(playerProvider);
    String line(PlayerState p, int words) => tr(
      'уроков ${p.completedLessons}, XP ${p.xp}, слов в повторении $words',
      'lessons: ${p.completedLessons}, XP: ${p.xp}, words in review: $words',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(tr('Заменить прогресс?', 'Replace your progress?')),
            content: Text(
              tr(
                'Копия от ${_date(b.created)}: ${line(b.player, b.vocab.cards.length)}.\n\n'
                    'Сейчас: ${line(now, ref.read(backupProvider).current().vocab.cards.length)}.\n\n'
                    'Текущий прогресс и настройки будут заменены. Это можно отменить на этом экране.',
                'Backup of ${_date(b.created)}: ${line(b.player, b.vocab.cards.length)}.\n\n'
                    'Now: ${line(now, ref.read(backupProvider).current().vocab.cards.length)}.\n\n'
                    'Your progress and settings will be replaced. You can undo this on this screen.',
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Отмена', 'Cancel'))),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Заменить', 'Replace'))),
            ],
          ),
    );
    return ok ?? false;
  }

  Future<void> _undo() => _run(() async {
    await ref.read(backupProvider).undo();
    _say(tr('Вернули прежний прогресс', 'Previous progress is back'));
  }, tr('Не удалось отменить восстановление', 'Could not undo the restore'));

  @override
  Widget build(BuildContext context) {
    // Rebuild after a restore changes the numbers.
    ref.watch(playerProvider);
    final service = ref.read(backupProvider);
    final saved = service.savedAt;
    final pal = context.pal;
    final reinstall = widget.reinstall;

    Widget step(int n, String title, String body, [Widget? action]) => Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('$n')),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(body), if (action != null) Padding(padding: const EdgeInsets.only(top: 8), child: action)],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(reinstall == null ? tr('Резервная копия', 'Backup') : tr('Переход на новую версию', 'Moving to the new version')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (reinstall != null) ...[
            Text(
              tr(
                'Версию ${reinstall.version?.display} нельзя поставить поверх этой: сменилась подпись приложения. '
                    'Выполните шаги по порядку, и прогресс сохранится.',
                'Version ${reinstall.version?.display} cannot be installed over this one: the app signature changed. '
                    'Follow the steps in order to keep your progress.',
              ),
              style: TextStyle(color: pal.text, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            step(
              1,
              tr('Сохраните копию', 'Save a backup'),
              tr('Выберите «Загрузки» или Google Drive и проверьте, что файл там появился.', 'Choose Downloads or Google Drive and check that the file is there.'),
              FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.save_alt_rounded), label: Text(tr('Сохранить', 'Save'))),
            ),
            step(
              2,
              tr('Скачайте новую версию', 'Download the new version'),
              tr('Файл скачает браузер. Пока не открывайте его.', 'Your browser downloads the file. Do not open it yet.'),
              OutlinedButton.icon(
                onPressed: _savedNow ? () => UpdateService.instance.openUrl(reinstallApkUrl(reinstall)) : null,
                icon: const Icon(Icons.download_rounded),
                label: Text(_savedNow ? tr('Скачать', 'Download') : tr('Сначала шаг 1', 'Do step 1 first')),
              ),
            ),
            step(3, tr('Удалите AybBen', 'Delete AybBen'), tr('Только когда копия и новый файл уже на месте.', 'Only once both the backup and the new file are there.')),
            step(4, tr('Установите новую версию', 'Install the new version'), tr('Откройте скачанный файл в «Загрузках».', 'Open the downloaded file in Downloads.')),
            step(5, tr('Восстановите прогресс', 'Restore your progress'), tr('В новой версии: Настройки → Резервная копия → Восстановить.', 'In the new version: Settings → Backup → Restore.')),
          ] else ...[
            Text(
              tr(
                'Копия хранит уроки, звёзды, XP, серию, мемы, настройки и словари. '
                    'Сохраните файл вне приложения: в «Загрузках», «Файлах» или облаке.',
                'A backup keeps your lessons, stars, XP, streak, memes, settings and dictionaries. '
                    'Save the file outside the app: in Downloads, Files or a cloud drive.',
              ),
              style: TextStyle(color: pal.text),
            ),
            const SizedBox(height: 8),
            Text(
              saved == null ? tr('Копию ещё не сохраняли', 'No backup saved yet') : tr('Последняя копия: ${_date(saved)}', 'Last backup: ${_date(saved)}'),
              style: TextStyle(color: pal.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.save_alt_rounded), label: Text(tr('Сохранить копию', 'Save a backup'))),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _busy ? null : _restore, icon: const Icon(Icons.restore_rounded), label: Text(tr('Восстановить из файла', 'Restore from a file'))),
            if (service.canUndo) ...[
              const SizedBox(height: 10),
              TextButton.icon(onPressed: _busy ? null : _undo, icon: const Icon(Icons.undo_rounded), label: Text(tr('Отменить восстановление', 'Undo the restore'))),
            ],
            if (defaultTargetPlatform == TargetPlatform.android) ...[
              const SizedBox(height: 20),
              Text(
                tr(
                  'Android тоже может сохранять прогресс в резервной копии Google, если она включена на телефоне. '
                      'Это происходит не сразу и не гарантирует восстановление, поэтому храните и файл.',
                  'Android may also keep your progress in the Google backup if it is on. '
                      'It is not immediate and a restore is not guaranteed, so keep a file too.',
                ),
                style: TextStyle(color: pal.textMuted, fontSize: 13),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
