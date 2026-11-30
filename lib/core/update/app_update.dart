import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';

// Выпуски берутся из публичного репозитория сайта: исходники закрыты, их релизы без входа не видны.
const kGitHubOwner = 'doepicai';
const kGitHubRepo = 'aybben-site';
const kFallbackAppVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.2');

/// Semantic version (`major.minor.patch` with optional `+build` and `-prerelease`).
class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.build = 0,
    this.isPreRelease = false,
    this.raw = '',
  });

  final int major;
  final int minor;
  final int patch;
  final int build;
  final bool isPreRelease;
  final String raw;

  static final _re = RegExp(r'^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:-([0-9A-Za-z.-]+))?(?:\+(\d+))?$');

  static AppVersion? tryParse(String input) {
    final trimmed = input.trim();
    final m = _re.firstMatch(trimmed);
    if (m == null) return null;
    return AppVersion(
      major: int.parse(m.group(1)!),
      minor: int.parse(m.group(2) ?? '0'),
      patch: int.parse(m.group(3) ?? '0'),
      isPreRelease: m.group(4) != null,
      build: int.parse(m.group(5) ?? '0'),
      raw: trimmed,
    );
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (isPreRelease != other.isPreRelease) return isPreRelease ? -1 : 1;
    return build.compareTo(other.build);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;
  bool operator <(AppVersion other) => compareTo(other) < 0;
  bool operator >=(AppVersion other) => compareTo(other) >= 0;
  bool operator <=(AppVersion other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch &&
      build == other.build &&
      isPreRelease == other.isPreRelease;

  @override
  int get hashCode => Object.hash(major, minor, patch, build, isPreRelease);

  String get display => '$major.$minor.$patch';

  @override
  String toString() => raw.isNotEmpty ? raw : display;
}

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;

  factory ReleaseAsset.fromJson(Map<String, dynamic> json) => ReleaseAsset(
    name: json['name'] as String? ?? '',
    downloadUrl: json['browser_download_url'] as String? ?? '',
    sizeBytes: (json['size'] as num?)?.toInt() ?? 0,
  );

  String get formattedSize {
    if (sizeBytes <= 0) return '';
    final mb = sizeBytes / (1024 * 1024);
    return tr('${mb.toStringAsFixed(1)} МБ', '${mb.toStringAsFixed(1)} MB');
  }
}

class GitHubRelease {
  const GitHubRelease({
    required this.tagName,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.prerelease,
    required this.draft,
    required this.assets,
    this.publishedAt,
  });

  final String tagName;
  final String name;
  final String body;
  final String htmlUrl;
  final bool prerelease;
  final bool draft;
  final List<ReleaseAsset> assets;
  final DateTime? publishedAt;

  AppVersion? get version => AppVersion.tryParse(tagName);

  factory GitHubRelease.fromJson(Map<String, dynamic> json) {
    final rawAssets = json['assets'] as List? ?? const [];
    final publishedRaw = json['published_at'] as String?;
    return GitHubRelease(
      tagName: json['tag_name'] as String? ?? '',
      name: json['name'] as String? ?? '',
      body: (json['body'] as String? ?? '').trim(),
      htmlUrl: json['html_url'] as String? ?? 'https://github.com/$kGitHubOwner/$kGitHubRepo/releases',
      prerelease: json['prerelease'] as bool? ?? false,
      draft: json['draft'] as bool? ?? false,
      assets: [
        for (final a in rawAssets)
          if (a is Map<String, dynamic>) ReleaseAsset.fromJson(a),
      ],
      publishedAt: publishedRaw == null ? null : DateTime.tryParse(publishedRaw),
    );
  }

  ReleaseAsset? assetForPlatform(TargetPlatform platform) {
    final valid = assets.where((a) => a.downloadUrl.isNotEmpty).toList();
    if (valid.isEmpty) return null;

    ReleaseAsset? firstWhereLower(bool Function(String lower) test) {
      for (final a in valid) {
        if (test(a.name.toLowerCase())) return a;
      }
      return null;
    }

    return switch (platform) {
      TargetPlatform.android => firstWhereLower((n) => n.endsWith('.apk')),
      TargetPlatform.windows =>
        firstWhereLower((n) => n.contains('win') && n.endsWith('.exe')) ??
            firstWhereLower((n) => n.contains('win') && n.endsWith('.zip')) ??
            firstWhereLower((n) => n.endsWith('.exe')) ??
            firstWhereLower((n) => n.endsWith('.zip')),
      TargetPlatform.iOS => firstWhereLower((n) => n.endsWith('.ipa')),
      TargetPlatform.macOS =>
        firstWhereLower((n) => n.endsWith('.dmg')) ??
            firstWhereLower((n) => n.contains('mac') && n.endsWith('.zip')),
      TargetPlatform.linux =>
        firstWhereLower((n) => n.endsWith('.appimage')) ??
            firstWhereLower((n) => n.endsWith('.deb')) ??
            firstWhereLower((n) => n.contains('linux') && n.endsWith('.tar.gz')),
      _ => null,
    };
  }
}

enum UpdateStatus { updateAvailable, upToDate, error }

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.currentVersion,
    this.release,
    this.errorMessage,
  });

  final UpdateStatus status;
  final AppVersion currentVersion;
  final GitHubRelease? release;
  final String? errorMessage;
}

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;

  @override
  String toString() => message;
}

class UpdateService {
  UpdateService._();
  static final instance = UpdateService._();

  static const _channel = MethodChannel('com.aybben.aybben/updater');

  static Uri get latestReleaseApiUri =>
      Uri.parse('https://api.github.com/repos/$kGitHubOwner/$kGitHubRepo/releases/latest');

  static String get releasesPageUrl => 'https://github.com/$kGitHubOwner/$kGitHubRepo/releases';

  Future<AppVersion> getCurrentVersion() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final raw = await _channel.invokeMethod<String>('getAppVersion');
        if (raw != null) {
          final parsed = AppVersion.tryParse(raw);
          if (parsed != null) return parsed;
        }
      } catch (_) {
        // Fall back to compile-time version in tests or if channel is unavailable.
      }
    }
    return AppVersion.tryParse(kFallbackAppVersion) ?? const AppVersion(major: 1, minor: 0, patch: 0);
  }

  /// Parses GitHub `/releases/latest` JSON and compares with [currentVersion].
  static UpdateCheckResult evaluateReleaseJson(String jsonBody, AppVersion currentVersion) {
    final decoded = jsonDecode(jsonBody);
    if (decoded is! Map<String, dynamic>) {
      return UpdateCheckResult(
        status: UpdateStatus.error,
        currentVersion: currentVersion,
        errorMessage: tr('Некорректный ответ GitHub', 'Invalid GitHub response'),
      );
    }
    final release = GitHubRelease.fromJson(decoded);
    final remoteVersion = release.version;
    if (release.draft || remoteVersion == null) {
      return UpdateCheckResult(status: UpdateStatus.upToDate, currentVersion: currentVersion, release: release);
    }
    if (remoteVersion > currentVersion) {
      return UpdateCheckResult(status: UpdateStatus.updateAvailable, currentVersion: currentVersion, release: release);
    }
    return UpdateCheckResult(status: UpdateStatus.upToDate, currentVersion: currentVersion, release: release);
  }

  Future<UpdateCheckResult> checkForUpdate({HttpClient? client}) async {
    final current = await getCurrentVersion();
    final http = client ?? HttpClient();
    http.connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await http.getUrl(latestReleaseApiUri).timeout(const Duration(seconds: 10));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'AybBen-App/${current.display}');
      final res = await req.close().timeout(const Duration(seconds: 10));
      final body = await res.transform(utf8.decoder).join();

      if (res.statusCode == 404) {
        // Repository has no published releases yet.
        return UpdateCheckResult(status: UpdateStatus.upToDate, currentVersion: current);
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return UpdateCheckResult(
          status: UpdateStatus.error,
          currentVersion: current,
          errorMessage: tr('GitHub вернул ошибку ${res.statusCode}', 'GitHub returned HTTP ${res.statusCode}'),
        );
      }
      return evaluateReleaseJson(body, current);
    } catch (_) {
      return UpdateCheckResult(
        status: UpdateStatus.error,
        currentVersion: current,
        errorMessage: tr('Не удалось проверить обновления. Проверь интернет.', 'Could not check for updates. Check your connection.'),
      );
    } finally {
      if (client == null) http.close();
    }
  }

  Future<void> openUrl(String url) async {
    if (Platform.isAndroid || Platform.isIOS) {
      await _channel.invokeMethod<void>('openUrl', {'url': url});
      return;
    }
    if (Platform.isWindows) {
      await Process.start('cmd', ['/c', 'start', '', url], runInShell: false);
      return;
    }
    if (Platform.isMacOS) {
      await Process.start('open', [url]);
      return;
    }
    if (Platform.isLinux) {
      await Process.start('xdg-open', [url]);
      return;
    }
  }

  bool canInstallInApp(GitHubRelease release) {
    final asset = release.assetForPlatform(defaultTargetPlatform);
    if (asset == null) return false;
    return Platform.isAndroid || Platform.isWindows;
  }

  Future<void> downloadAndInstall(
    GitHubRelease release, {
    required void Function(double? progress, String status) onProgress,
  }) async {
    final asset = release.assetForPlatform(defaultTargetPlatform);
    if (asset == null || !canInstallInApp(release)) {
      await openUrl(release.htmlUrl);
      return;
    }

    if (Platform.isAndroid) {
      await _downloadAndInstallAndroid(asset, onProgress: onProgress);
      return;
    }
    if (Platform.isWindows) {
      await _downloadAndInstallWindows(asset, release.htmlUrl, onProgress: onProgress);
      return;
    }
    await openUrl(release.htmlUrl);
  }

  Future<File> _downloadFile(
    ReleaseAsset asset,
    String targetPath, {
    required void Function(double? progress, String status) onProgress,
  }) async {
    onProgress(0, tr('Загрузка ${asset.name}...', 'Downloading ${asset.name}...'));
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await http.getUrl(Uri.parse(asset.downloadUrl));
      req.headers.set(HttpHeaders.userAgentHeader, 'AybBen-App');
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw UpdateException(tr('Ошибка загрузки (${res.statusCode})', 'Download failed (${res.statusCode})'));
      }

      final total = res.contentLength > 0 ? res.contentLength : asset.sizeBytes;
      final file = File(targetPath);
      await file.parent.create(recursive: true);
      final sink = file.openWrite();
      var received = 0;
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            final pct = (received / total).clamp(0.0, 1.0);
            final recMb = (received / (1024 * 1024)).toStringAsFixed(1);
            final totMb = (total / (1024 * 1024)).toStringAsFixed(1);
            onProgress(pct, tr('Загрузка: $recMb / $totMb МБ', 'Downloading: $recMb / $totMb MB'));
          } else {
            final recMb = (received / (1024 * 1024)).toStringAsFixed(1);
            onProgress(null, tr('Загрузка: $recMb МБ', 'Downloading: $recMb MB'));
          }
        }
      } finally {
        await sink.close();
      }
      return file;
    } finally {
      http.close();
    }
  }

  Future<void> _downloadAndInstallAndroid(
    ReleaseAsset asset, {
    required void Function(double? progress, String status) onProgress,
  }) async {
    final cacheDir = await _channel.invokeMethod<String>('getCacheDir');
    if (cacheDir == null || cacheDir.isEmpty) {
      throw UpdateException(tr('Нет доступа к папке кэша', 'Cannot access cache directory'));
    }
    final apkPath = '$cacheDir${Platform.pathSeparator}update.apk';
    await _downloadFile(asset, apkPath, onProgress: onProgress);

    onProgress(1.0, tr('Запуск установщика...', 'Starting installer...'));
    final result = await _channel.invokeMethod<String>('installApk', {'path': apkPath});
    if (result == 'needs_permission') {
      throw UpdateException(
        tr(
          'Разреши установку из неизвестных источников для AybBen и нажми «Обновить» ещё раз.',
          'Allow installing unknown apps for AybBen in Settings, then tap Update again.',
        ),
      );
    }
  }

  Future<void> _downloadAndInstallWindows(
    ReleaseAsset asset,
    String fallbackUrl, {
    required void Function(double? progress, String status) onProgress,
  }) async {
    final workDir = Directory('${Directory.systemTemp.path}${Platform.pathSeparator}AybBenUpdate');
    if (await workDir.exists()) {
      await workDir.delete(recursive: true);
    }
    await workDir.create(recursive: true);

    final downloadPath = '${workDir.path}${Platform.pathSeparator}${asset.name}';
    await _downloadFile(asset, downloadPath, onProgress: onProgress);

    if (asset.name.toLowerCase().endsWith('.exe')) {
      onProgress(1.0, tr('Запуск установщика...', 'Starting installer...'));
      await Process.start(downloadPath, [], mode: ProcessStartMode.detached);
      exit(0);
    }

    if (!asset.name.toLowerCase().endsWith('.zip')) {
      await openUrl(fallbackUrl);
      return;
    }

    onProgress(null, tr('Распаковка обновления...', 'Extracting update...'));
    final extractDir = Directory('${workDir.path}${Platform.pathSeparator}extracted');
    await extractDir.create(recursive: true);
    final expand = await Process.run('powershell', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      "Expand-Archive -Path '${downloadPath.replaceAll("'", "''")}' -DestinationPath '${extractDir.path.replaceAll("'", "''")}' -Force",
    ]);
    if (expand.exitCode != 0) {
      throw UpdateException(tr('Не удалось распаковать архив обновления', 'Failed to extract update archive'));
    }

    // Locate the folder containing aybben.exe (supports both flat zip and AybBen/ subfolder).
    final exeName = File(Platform.resolvedExecutable).uri.pathSegments.last;
    var sourceDir = extractDir.path;
    await for (final entity in extractDir.list(recursive: true, followLinks: false)) {
      if (entity is File && entity.uri.pathSegments.last.toLowerCase() == exeName.toLowerCase()) {
        sourceDir = entity.parent.path;
        break;
      }
    }

    final appDir = File(Platform.resolvedExecutable).parent.path;
    final scriptFile = File('${workDir.path}${Platform.pathSeparator}apply_update.cmd');
    final exePath = Platform.resolvedExecutable;
    await scriptFile.writeAsString(
      '@echo off\r\n'
      'timeout /t 2 /nobreak > nul\r\n'
      'xcopy /E /Y /I "$sourceDir\\*" "$appDir\\" > nul\r\n'
      'start "" "$exePath"\r\n'
      'exit\r\n',
    );

    onProgress(1.0, tr('Перезапуск приложения...', 'Restarting app...'));
    await Process.start('cmd', ['/c', scriptFile.path], mode: ProcessStartMode.detached);
    exit(0);
  }
}

class UpdateState {
  const UpdateState({
    this.isChecking = false,
    this.currentVersion,
    this.availableRelease,
    this.lastCheckedAt,
    this.lastError,
  });

  final bool isChecking;
  final AppVersion? currentVersion;
  final GitHubRelease? availableRelease;
  final DateTime? lastCheckedAt;
  final String? lastError;

  UpdateState copyWith({
    bool? isChecking,
    AppVersion? currentVersion,
    GitHubRelease? availableRelease,
    bool clearAvailableRelease = false,
    DateTime? lastCheckedAt,
    String? lastError,
    bool clearLastError = false,
  }) => UpdateState(
    isChecking: isChecking ?? this.isChecking,
    currentVersion: currentVersion ?? this.currentVersion,
    availableRelease: clearAvailableRelease ? null : (availableRelease ?? this.availableRelease),
    lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    lastError: clearLastError ? null : (lastError ?? this.lastError),
  );
}

final updateProvider = NotifierProvider<UpdateNotifier, UpdateState>(UpdateNotifier.new);

class UpdateNotifier extends Notifier<UpdateState> {
  static const _autoCheckInterval = Duration(hours: 6);
  bool _autoCheckedThisSession = false;

  @override
  UpdateState build() => const UpdateState();

  Future<void> initVersion() async {
    if (state.currentVersion != null) return;
    final v = await UpdateService.instance.getCurrentVersion();
    state = state.copyWith(currentVersion: v);
  }

  /// Checks GitHub in the background at most once per session (and throttled).
  /// Returns the new [GitHubRelease] only if an update is available and not skipped.
  Future<GitHubRelease?> checkAutomatically({required String skippedVersion}) async {
    if (_autoCheckedThisSession) return null;
    _autoCheckedThisSession = true;

    final last = state.lastCheckedAt;
    if (last != null && DateTime.now().difference(last) < _autoCheckInterval) {
      return null;
    }

    final res = await checkNow();
    if (res.status == UpdateStatus.updateAvailable &&
        res.release != null &&
        res.release!.tagName != skippedVersion) {
      return res.release;
    }
    return null;
  }

  Future<UpdateCheckResult> checkNow() async {
    state = state.copyWith(isChecking: true, clearLastError: true);
    final res = await UpdateService.instance.checkForUpdate();
    state = state.copyWith(
      isChecking: false,
      currentVersion: res.currentVersion,
      availableRelease: res.status == UpdateStatus.updateAvailable ? res.release : null,
      clearAvailableRelease: res.status == UpdateStatus.upToDate,
      lastCheckedAt: DateTime.now(),
      lastError: res.errorMessage,
    );
    return res;
  }
}
