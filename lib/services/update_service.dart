import 'dart:convert';
import 'dart:io';

import 'native_bridge.dart';

class UpdateInfo {
  final bool hasUpdate;
  final String latestVersion;
  final String currentVersion;
  final String? downloadUrl;
  final String releaseNotes;
  final String releasePageUrl;
  final int assetSizeBytes;
  final String? sha256Expected;

  const UpdateInfo({
    required this.hasUpdate,
    required this.latestVersion,
    required this.currentVersion,
    required this.downloadUrl,
    required this.releaseNotes,
    required this.releasePageUrl,
    required this.assetSizeBytes,
    this.sha256Expected,
  });

  factory UpdateInfo.none(String currentVersion) => UpdateInfo(
        hasUpdate: false,
        latestVersion: currentVersion,
        currentVersion: currentVersion,
        downloadUrl: null,
        releaseNotes: '',
        releasePageUrl: UpdateService.releasesPageUrl,
        assetSizeBytes: 0,
      );
}

class UpdateService {
  UpdateService._();

  static final UpdateService instance = UpdateService._();

  static const String repoOwner = 'RohitKSahoo';
  static const String repoName = 'Notify';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/$repoOwner/$repoName/releases';
  static const Duration silentCooldown = Duration(hours: 6);

  /// Returns true strictly when [latest] is a newer SemVer than [current].
  /// Never falls back to string inequality to avoid downgrade prompts.
  static bool isNewerVersion(String current, String latest) {
    final cur = _parseSemVer(current);
    final lat = _parseSemVer(latest);
    if (cur == null || lat == null) return false;

    for (var i = 0; i < 3; i++) {
      if (lat.core[i] > cur.core[i]) return true;
      if (lat.core[i] < cur.core[i]) return false;
    }

    // Equal core: stable (preRelease == null) > pre-release (preRelease != null).
    if (cur.preRelease != null && lat.preRelease == null) return true;
    if (cur.preRelease == null && lat.preRelease != null) return false;
    if (cur.preRelease != null && lat.preRelease != null) {
      return lat.preRelease!.compareTo(cur.preRelease!) > 0;
    }
    return false;
  }

  static _SemVer? _parseSemVer(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx != -1) {
      cleaned = cleaned.substring(0, plusIdx);
    }
    String? preRelease;
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx != -1) {
      preRelease = cleaned.substring(dashIdx + 1).trim();
      cleaned = cleaned.substring(0, dashIdx);
      if (preRelease.isEmpty) preRelease = null;
    }

    final parts = cleaned.split('.');
    if (parts.isEmpty || parts.length > 3) return null;
    final nums = <int>[0, 0, 0];
    for (var i = 0; i < parts.length; i++) {
      final parsed = int.tryParse(parts[i].trim());
      if (parsed == null || parsed < 0) return null;
      nums[i] = parsed;
    }
    return _SemVer(nums, preRelease);
  }

  /// Selects the best matching `.apk` asset for [supportedAbis], falling back
  /// to a universal APK or the first `.apk`.
  static Map<String, dynamic>? selectBestApkAsset(
    List<dynamic> assets,
    List<String> supportedAbis,
  ) {
    final apks = assets
        .whereType<Map<dynamic, dynamic>>()
        .map((a) => Map<String, dynamic>.from(a))
        .where((a) =>
            (a['name'] as String? ?? '').toLowerCase().endsWith('.apk'))
        .toList();
    if (apks.isEmpty) return null;
    if (apks.length == 1) return apks.first;

    for (final abi in supportedAbis) {
      final needle = abi.toLowerCase();
      for (final asset in apks) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        if (name.contains(needle)) return asset;
      }
    }
    for (final asset in apks) {
      final name = (asset['name'] as String? ?? '').toLowerCase();
      if (name.contains('universal')) return asset;
    }
    return apks.first;
  }

  static String? extractExpectedSha256(Map<String, dynamic> asset) {
    final digest = asset['digest'] as String?;
    if (digest == null || digest.isEmpty) return null;
    if (digest.startsWith('sha256:')) {
      final hex = digest.substring('sha256:'.length).trim();
      return hex.length == 64 ? hex : null;
    }
    return digest.trim().length == 64 ? digest.trim() : null;
  }

  Future<UpdateInfo> checkForUpdates({bool force = false}) async {
    final prefs = await NativeBridge.instance.getUpdatePrefs();
    final currentVersion = (prefs['versionName'] as String?) ?? '1.0.0';
    final supportedAbis = (prefs['supportedAbis'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final savedEtag = (prefs['etag'] as String?) ?? '';
    final lastCheckedAt = (prefs['lastCheckedAt'] as num?)?.toInt() ?? 0;
    final cachedJson = (prefs['cachedJson'] as String?) ?? '';
    final skippedVersion = (prefs['skippedVersion'] as String?) ?? '';

    if (!force) {
      await NativeBridge.instance.cleanupOldApks();
      final elapsedMs = DateTime.now().millisecondsSinceEpoch - lastCheckedAt;
      if (lastCheckedAt > 0 &&
          elapsedMs >= 0 &&
          elapsedMs < silentCooldown.inMilliseconds &&
          cachedJson.isNotEmpty) {
        return _parseReleaseJson(
          cachedJson,
          currentVersion: currentVersion,
          supportedAbis: supportedAbis,
          skippedVersion: skippedVersion,
          respectSkipped: true,
        );
      }
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(Uri.parse(latestReleaseApiUrl));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Notify/$currentVersion');
      if (savedEtag.isNotEmpty && cachedJson.isNotEmpty) {
        req.headers.set(HttpHeaders.ifNoneMatchHeader, savedEtag);
      }

      final resp = await req.close();
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      if (resp.statusCode == HttpStatus.notModified && cachedJson.isNotEmpty) {
        await NativeBridge.instance.saveUpdatePrefs(lastCheckedAt: nowMs);
        return _parseReleaseJson(
          cachedJson,
          currentVersion: currentVersion,
          supportedAbis: supportedAbis,
          skippedVersion: skippedVersion,
          respectSkipped: !force,
        );
      }

      if (resp.statusCode != HttpStatus.ok) {
        return UpdateInfo.none(currentVersion);
      }

      final body = await resp.transform(utf8.decoder).join();
      final newEtag = resp.headers.value(HttpHeaders.etagHeader) ?? '';
      await NativeBridge.instance.saveUpdatePrefs(
        etag: newEtag,
        lastCheckedAt: nowMs,
        cachedJson: body,
      );

      return _parseReleaseJson(
        body,
        currentVersion: currentVersion,
        supportedAbis: supportedAbis,
        skippedVersion: skippedVersion,
        respectSkipped: !force,
      );
    } catch (_) {
      return UpdateInfo.none(currentVersion);
    } finally {
      client.close(force: true);
    }
  }

  UpdateInfo _parseReleaseJson(
    String rawJson, {
    required String currentVersion,
    required List<String> supportedAbis,
    required String skippedVersion,
    required bool respectSkipped,
  }) {
    try {
      final json = jsonDecode(rawJson) as Map<String, dynamic>;
      if (json['draft'] == true || json['prerelease'] == true) {
        return UpdateInfo.none(currentVersion);
      }

      final rawTag = (json['tag_name'] as String?) ?? '';
      final normalizedLatest =
          rawTag.startsWith('v') || rawTag.startsWith('V')
              ? rawTag.substring(1)
              : rawTag;

      if (respectSkipped &&
          skippedVersion.isNotEmpty &&
          normalizedLatest == skippedVersion) {
        return UpdateInfo.none(currentVersion);
      }

      if (!isNewerVersion(currentVersion, normalizedLatest)) {
        return UpdateInfo.none(currentVersion);
      }

      final assets = (json['assets'] as List<dynamic>?) ?? const [];
      final bestApk = selectBestApkAsset(assets, supportedAbis);
      final downloadUrl = bestApk?['browser_download_url'] as String?;
      final assetSize = (bestApk?['size'] as num?)?.toInt() ?? 0;
      final sha256 =
          bestApk != null ? extractExpectedSha256(bestApk) : null;

      final body = (json['body'] as String?)?.trim() ?? '';
      return UpdateInfo(
        hasUpdate: true,
        latestVersion: normalizedLatest,
        currentVersion: currentVersion,
        downloadUrl: downloadUrl,
        releaseNotes:
            body.isEmpty ? 'Bug fixes and improvements.' : body,
        releasePageUrl:
            (json['html_url'] as String?) ?? releasesPageUrl,
        assetSizeBytes: assetSize,
        sha256Expected: sha256,
      );
    } catch (_) {
      return UpdateInfo.none(currentVersion);
    }
  }

  Future<void> skipVersion(String version) async {
    await NativeBridge.instance.saveUpdatePrefs(skippedVersion: version);
  }

  Future<String> downloadApk(
    UpdateInfo info, {
    required void Function(double progress) onProgress,
  }) async {
    final urlStr = info.downloadUrl;
    if (urlStr == null || urlStr.isEmpty) {
      throw Exception('No APK download URL found in release.');
    }

    final prefs = await NativeBridge.instance.getUpdatePrefs();
    final cacheDir = prefs['cacheDir'] as String?;
    if (cacheDir == null || cacheDir.isEmpty) {
      throw Exception('Cache directory unavailable.');
    }

    final updatesDir = Directory('$cacheDir${Platform.pathSeparator}updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    final safeVer = info.latestVersion.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final finalPath =
        '${updatesDir.path}${Platform.pathSeparator}update-$safeVer.apk';
    final tmpFile = File('$finalPath.tmp');
    final finalFile = File(finalPath);

    if (await tmpFile.exists()) await tmpFile.delete();
    if (await finalFile.exists()) await finalFile.delete();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..autoUncompress = false;
    try {
      Uri currentUri = Uri.parse(urlStr);
      HttpClientResponse? response;
      for (var hop = 0; hop < 6; hop++) {
        final req = await client.getUrl(currentUri);
        req.followRedirects = false;
        req.headers.set(
          HttpHeaders.userAgentHeader,
          'Notify/${info.currentVersion}',
        );
        final resp = await req.close();
        if (resp.isRedirect ||
            resp.statusCode == 301 ||
            resp.statusCode == 302 ||
            resp.statusCode == 303 ||
            resp.statusCode == 307 ||
            resp.statusCode == 308) {
          final loc = resp.headers.value(HttpHeaders.locationHeader);
          await resp.drain<void>();
          if (loc == null || loc.isEmpty) {
            throw Exception('Invalid redirect from GitHub.');
          }
          currentUri = currentUri.resolve(loc);
          continue;
        }
        response = resp;
        break;
      }

      if (response == null) {
        throw Exception('Too many redirects while downloading APK.');
      }
      if (response.statusCode != HttpStatus.ok) {
        throw Exception('Download failed (HTTP ${response.statusCode}).');
      }

      final totalBytes = response.contentLength > 0
          ? response.contentLength
          : info.assetSizeBytes;
      final sink = tmpFile.openWrite();
      var received = 0;
      var lastReportedPct = -1;
      var lastReportMs = 0;

      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0) {
            final ratio = (received / totalBytes).clamp(0.0, 1.0);
            final pct = (ratio * 100).floor();
            final nowMs = DateTime.now().millisecondsSinceEpoch;
            if (pct != lastReportedPct &&
                (pct == 100 || nowMs - lastReportMs >= 50)) {
              lastReportedPct = pct;
              lastReportMs = nowMs;
              onProgress(ratio);
            }
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (received <= 0 ||
          (response.contentLength > 0 && received != response.contentLength)) {
        if (await tmpFile.exists()) await tmpFile.delete();
        throw Exception('Downloaded APK was incomplete.');
      }

      await tmpFile.rename(finalPath);

      if (info.sha256Expected != null) {
        final verified = await NativeBridge.instance.verifyApkSha256(
          finalPath,
          info.sha256Expected!,
        );
        if (!verified) {
          if (await finalFile.exists()) await finalFile.delete();
          throw Exception('APK checksum verification failed.');
        }
      }

      return finalPath;
    } finally {
      client.close(force: true);
    }
  }
}

class _SemVer {
  final List<int> core;
  final String? preRelease;

  const _SemVer(this.core, this.preRelease);
}
