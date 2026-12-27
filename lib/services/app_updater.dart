// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';

const String kKhataAppVersion = '1.4.0';
const String kKhataGitHubRepo = 'arpanhyd/khata-mobile';

typedef UpdaterHttpGet =
    Future<({int statusCode, String body})> Function(Uri uri);

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.tagName,
    required this.releaseNotes,
    required this.releaseUrl,
    this.apkDownloadUrl,
    this.apkSizeBytes,
  });

  final String currentVersion;
  final String latestVersion;
  final String tagName;
  final String releaseNotes;
  final String releaseUrl;
  final String? apkDownloadUrl;
  final int? apkSizeBytes;

  bool get hasUpdate => compareSemVer(latestVersion, currentVersion) > 0;
}

/// Compares two semantic version strings (e.g. `v1.2.0+2` vs `1.1.1`).
/// Returns positive if [a] > [b], 0 if equal, negative if [a] < [b].
int compareSemVer(String a, String b) {
  final partsA = _parseSemVerParts(a);
  final partsB = _parseSemVerParts(b);
  for (var i = 0; i < 3; i++) {
    if (partsA[i] != partsB[i]) {
      return partsA[i].compareTo(partsB[i]);
    }
  }
  return 0;
}

List<int> _parseSemVerParts(String raw) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
    cleaned = cleaned.substring(1);
  }
  cleaned = cleaned.split('+').first.split('-').first;
  final segments = cleaned.split('.');
  return List<int>.generate(3, (i) {
    if (i >= segments.length) return 0;
    return int.tryParse(segments[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  });
}

String formatApkSize(int bytes) {
  if (bytes <= 0) return '';
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}

class AppUpdater {
  AppUpdater({
    UpdaterHttpGet? httpGet,
    this.repo = kKhataGitHubRepo,
    this.timeout = const Duration(seconds: 6),
  }) : _httpGet = httpGet;

  final UpdaterHttpGet? _httpGet;
  final String repo;
  final Duration timeout;

  Future<({int statusCode, String body})> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'KhataMobile/$kKhataAppVersion',
      );
      final response = await request.close().timeout(timeout);
      final body = await response.transform(utf8.decoder).join().timeout(timeout);
      return (statusCode: response.statusCode, body: body);
    } finally {
      client.close(force: true);
    }
  }

  /// Checks GitHub's latest release for [repo]. Returns `null` if unreachable or
  /// if no published release exists.
  Future<AppUpdateInfo?> checkForUpdate({
    String currentVersion = kKhataAppVersion,
  }) async {
    final uri = Uri.parse('https://api.github.com/repos/$repo/releases/latest');
    try {
      final fn = _httpGet ?? _defaultHttpGet;
      final res = await fn(uri);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return null;
      }

      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;

      final tagName = (decoded['tag_name'] as String?)?.trim() ?? '';
      if (tagName.isEmpty) return null;

      final htmlUrl =
          (decoded['html_url'] as String?)?.trim() ??
          'https://github.com/$repo/releases/latest';
      final notes = (decoded['body'] as String?)?.trim() ?? '';

      String? apkUrl;
      int? apkSize;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is Map<String, dynamic>) {
            final name = (item['name'] as String?) ?? '';
            if (name.toLowerCase().endsWith('.apk')) {
              apkUrl = (item['browser_download_url'] as String?)?.trim();
              final rawSize = item['size'];
              if (rawSize is int) apkSize = rawSize;
              break;
            }
          }
        }
      }

      return AppUpdateInfo(
        currentVersion: currentVersion,
        latestVersion: tagName.replaceFirst(RegExp(r'^[vV]'), ''),
        tagName: tagName,
        releaseNotes: notes,
        releaseUrl: htmlUrl,
        apkDownloadUrl: apkUrl,
        apkSizeBytes: apkSize,
      );
    } catch (_) {
      return null;
    }
  }
}

Future<void> showAppUpdateDialog(BuildContext context, AppUpdateInfo info) async {
  final kc = context.khata;
  final sizeLabel = info.apkSizeBytes != null
      ? ' · ${formatApkSize(info.apkSizeBytes!)}'
      : '';
  final notes = info.releaseNotes.length > 500
      ? '${info.releaseNotes.substring(0, 500).trimRight()}…'
      : info.releaseNotes;

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Update available (${info.tagName})'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Installed: v${info.currentVersion}$sizeLabel',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: kc.inkMuted,
              ),
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                notes,
                style: TextStyle(fontSize: 13, height: 1.45, color: kc.ink),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              info.apkDownloadUrl != null
                  ? 'Tapping Download APK opens the signed release APK in your browser to install over Khata.'
                  : 'Tapping Open Release opens the GitHub Releases page to download the latest APK.',
              style: TextStyle(fontSize: 12, color: kc.inkMuted),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Later'),
        ),
        FilledButton.icon(
          onPressed: () async {
            final target = Uri.parse(info.apkDownloadUrl ?? info.releaseUrl);
            Navigator.of(ctx).pop();
            final launched = await launchUrl(
              target,
              mode: LaunchMode.externalApplication,
            );
            if (!launched && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not open browser for update download.'),
                ),
              );
            }
          },
          icon: const Icon(Icons.system_update_rounded, size: 18),
          label: Text(info.apkDownloadUrl != null ? 'Download APK' : 'Open Release'),
        ),
      ],
    ),
  );
}
