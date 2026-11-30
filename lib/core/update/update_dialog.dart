import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/meta/player_state.dart';
import '../backup/backup_screen.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/juice.dart';
import 'app_update.dart';

Future<void> showUpdateDialog(
  BuildContext context, {
  required GitHubRelease release,
  required AppVersion currentVersion,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _UpdateDialog(release: release, currentVersion: currentVersion),
  );
}

class _UpdateDialog extends ConsumerStatefulWidget {
  const _UpdateDialog({required this.release, required this.currentVersion});

  final GitHubRelease release;
  final AppVersion currentVersion;

  @override
  ConsumerState<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<_UpdateDialog> {
  bool _busy = false;
  double? _progress;
  String _status = '';
  String? _error;

  Future<void> _startUpdate() async {
    // Installing over this version would fail: walk the player through the move instead.
    if (needsReinstall(widget.currentVersion, widget.release.version, defaultTargetPlatform)) {
      await openBackupScreen(Navigator.of(context)..pop(), reinstall: widget.release);
      return;
    }
    setState(() {
      _busy = true;
      _progress = null;
      _status = tr('Подготовка...', 'Preparing...');
      _error = null;
    });

    try {
      await UpdateService.instance.downloadAndInstall(
        widget.release,
        onProgress: (progress, status) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
            _status = status;
          });
        },
      );
      if (mounted) {
        setState(() => _busy = false);
      }
    } on UpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = tr(
          'Не удалось загрузить обновление. Попробуй открыть страницу на GitHub.',
          'Could not download the update. Try opening the GitHub release page.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final rel = widget.release;
    final asset = rel.assetForPlatform(defaultTargetPlatform);
    final inApp = UpdateService.instance.canInstallInApp(rel);
    final remoteLabel = rel.version?.display ?? rel.tagName;
    final sizeText = asset?.formattedSize ?? '';

    return Dialog(
      backgroundColor: pal.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: AppColors.goldDeep.withValues(alpha: .7), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.apricot.withValues(alpha: .16),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.system_update_rounded, size: 32, color: AppColors.apricot),
            ),
            const SizedBox(height: 12),
            Text(
              tr('Доступно обновление!', 'Update available!'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: pal.text),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: pal.glassStrong,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.goldDeep.withValues(alpha: .5)),
                  ),
                  child: Text(
                    'v${widget.currentVersion.display}  →  v$remoteLabel',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: pal.text),
                  ),
                ),
                if (sizeText.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: pal.glassStrong,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      sizeText,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: pal.textMuted),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: pal.isDark ? Colors.black26 : AppColors.cream,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: pal.textMuted.withValues(alpha: .18)),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    rel.body.isNotEmpty
                        ? rel.body
                        : tr('Вышла новая версия AybBen на GitHub.', 'A new version of AybBen is available on GitHub.'),
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: pal.isDark ? pal.text : AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            if (_busy) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 10,
                  color: AppColors.apricot,
                  backgroundColor: pal.textMuted.withValues(alpha: .2),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: pal.textMuted),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: pal.danger),
              ),
            ],
            const SizedBox(height: 16),
            JuicyButton(
              label:
                  _busy
                      ? tr('Загрузка...', 'Downloading...')
                      : (inApp ? tr('Обновить', 'Update') : tr('Скачать на GitHub', 'Download on GitHub')),
              icon: inApp ? Icons.download_rounded : Icons.open_in_new_rounded,
              height: 52,
              fontSize: 17,
              expand: true,
              onTap: _busy ? null : _startUpdate,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => UpdateService.instance.openUrl(rel.htmlUrl),
                  child: Text(
                    tr('GitHub', 'GitHub'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: pal.textMuted),
                  ),
                ),
                TextButton(
                  onPressed:
                      _busy
                          ? null
                          : () {
                            ref.read(playerProvider.notifier).setSkippedUpdateVersion(rel.tagName);
                            Navigator.of(context).pop();
                          },
                  child: Text(
                    tr('Пропустить', 'Skip'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: pal.textMuted),
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: Text(
                    tr('Позже', 'Later'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: pal.accent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
