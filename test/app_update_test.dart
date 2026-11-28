import 'dart:convert';

import 'package:aybben/core/update/app_update.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppVersion', () {
    test('parses standard, v-prefixed, build, and prerelease tags', () {
      expect(AppVersion.tryParse('1.0.0'), const AppVersion(major: 1, minor: 0, patch: 0));
      expect(AppVersion.tryParse('v2.3.4'), const AppVersion(major: 2, minor: 3, patch: 4));
      expect(AppVersion.tryParse('1.2.3+15'), const AppVersion(major: 1, minor: 2, patch: 3, build: 15));
      expect(
        AppVersion.tryParse('v1.5.0-beta.1'),
        const AppVersion(major: 1, minor: 5, patch: 0, isPreRelease: true),
      );
      expect(AppVersion.tryParse('not-a-version'), isNull);
    });

    test('compares versions accurately', () {
      final v100 = AppVersion.tryParse('1.0.0')!;
      final v101 = AppVersion.tryParse('v1.0.1')!;
      final v110 = AppVersion.tryParse('1.1.0')!;
      final v200 = AppVersion.tryParse('2.0.0')!;
      final v101Pre = AppVersion.tryParse('1.0.1-rc.1')!;
      final v101Build2 = AppVersion.tryParse('1.0.1+2')!;

      expect(v101 > v100, isTrue);
      expect(v110 > v101, isTrue);
      expect(v200 > v110, isTrue);
      expect(v101 > v101Pre, isTrue);
      expect(v101Build2 > v101, isTrue);
      expect(v100 == AppVersion.tryParse('v1.0.0'), isTrue);
    });
  });

  group('GitHubRelease evaluation', () {
    final sampleJson = jsonEncode({
      'tag_name': 'v1.2.0',
      'name': 'AybBen 1.2.0',
      'body': '- Added new lessons\n- Fixed audio',
      'html_url': 'https://github.com/arsenikt/AybBen/releases/tag/v1.2.0',
      'prerelease': false,
      'draft': false,
      'assets': [
        {
          'name': 'app-release.apk',
          'browser_download_url': 'https://github.com/arsenikt/AybBen/releases/download/v1.2.0/app-release.apk',
          'size': 25 * 1024 * 1024,
        },
        {
          'name': 'AybBen-windows-x64.zip',
          'browser_download_url':
              'https://github.com/arsenikt/AybBen/releases/download/v1.2.0/AybBen-windows-x64.zip',
          'size': 30 * 1024 * 1024,
        },
        {
          'name': 'AybBen-ios-unsigned.ipa',
          'browser_download_url':
              'https://github.com/arsenikt/AybBen/releases/download/v1.2.0/AybBen-ios-unsigned.ipa',
          'size': 20 * 1024 * 1024,
        },
      ],
    });

    test('detects updateAvailable when remote tag is newer', () {
      final res = UpdateService.evaluateReleaseJson(sampleJson, AppVersion.tryParse('1.0.0')!);
      expect(res.status, UpdateStatus.updateAvailable);
      expect(res.release?.tagName, 'v1.2.0');
      expect(res.release?.body, contains('Added new lessons'));
    });

    test('returns upToDate when current version matches or is newer', () {
      final same = UpdateService.evaluateReleaseJson(sampleJson, AppVersion.tryParse('1.2.0')!);
      expect(same.status, UpdateStatus.upToDate);

      final newer = UpdateService.evaluateReleaseJson(sampleJson, AppVersion.tryParse('1.3.0')!);
      expect(newer.status, UpdateStatus.upToDate);
    });

    test('selects the right asset per platform', () {
      final res = UpdateService.evaluateReleaseJson(sampleJson, AppVersion.tryParse('1.0.0')!);
      final rel = res.release!;
      expect(rel.assetForPlatform(TargetPlatform.android)?.name, 'app-release.apk');
      expect(rel.assetForPlatform(TargetPlatform.windows)?.name, 'AybBen-windows-x64.zip');
      expect(rel.assetForPlatform(TargetPlatform.iOS)?.name, 'AybBen-ios-unsigned.ipa');
    });
  });
}
