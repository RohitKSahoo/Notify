import 'package:flutter/services.dart';
import '../models/models.dart';

class NativeBridge {
  NativeBridge._();
  static final NativeBridge instance = NativeBridge._();

  static const MethodChannel _method = MethodChannel('com.notify/methods');
  static const EventChannel _events = EventChannel('com.notify/events');

  Stream<Map<dynamic, dynamic>>? _eventStream;
  List<AppConfig>? _cachedApps;

  Stream<Map<dynamic, dynamic>> get events {
    _eventStream ??= _events
        .receiveBroadcastStream()
        .where((e) => e is Map)
        .cast<Map<dynamic, dynamic>>();
    return _eventStream!;
  }

  Future<SystemStatus> getSystemStatus() async {
    final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getSystemStatus');
    return res == null ? SystemStatus.empty() : SystemStatus.fromMap(res);
  }

  Future<void> openNotificationListenerSettings() async {
    await _method.invokeMethod('openNotificationListenerSettings');
  }

  Future<void> openDndPolicySettings() async {
    await _method.invokeMethod('openDndPolicySettings');
  }

  Future<void> openBatteryOptimizationSettings() async {
    await _method.invokeMethod('openBatteryOptimizationSettings');
  }

  Future<void> openOemAutostartSettings() async {
    await _method.invokeMethod('openOemAutostartSettings');
  }

  Future<void> openUrl(String url) async {
    await _method.invokeMethod('openUrl', {'url': url});
  }

  Future<bool> consumeDashboardIntro() async {
    final res = await _method.invokeMethod<bool>('consumeDashboardIntro');
    return res == true;
  }

  Future<void> requestPostNotificationsPermission() async {
    await _method.invokeMethod('requestPostNotificationsPermission');
  }

  Future<void> requestCallPermissions() async {
    await _method.invokeMethod('requestCallPermissions');
  }

  List<AppConfig>? get cachedApplications => _cachedApps;

  Future<List<AppConfig>> getInstalledApplications({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedApps != null) {
      return _cachedApps!;
    }
    final list = await _method.invokeMethod<List<dynamic>>('getInstalledApplications');
    if (list == null) return [];
    final parsed = list
        .whereType<Map<dynamic, dynamic>>()
        .map(AppConfig.fromMap)
        .toList();
    _cachedApps = parsed;
    return parsed;
  }

  Future<void> updateAppConfig(AppConfig config) async {
    await _method.invokeMethod('updateAppConfig', config.toMap());
    if (_cachedApps != null) {
      _cachedApps = _cachedApps!
          .map((a) => a.packageName == config.packageName ? config : a)
          .toList();
    }
  }

  Future<void> bulkUpdateApps(List<AppConfig> configs) async {
    await _method.invokeMethod(
      'bulkUpdateApps',
      configs.map((c) => c.toMap()).toList(),
    );
    if (_cachedApps != null) {
      final map = {for (final c in configs) c.packageName: c};
      _cachedApps = _cachedApps!.map((a) => map[a.packageName] ?? a).toList();
    }
  }

  Future<GlobalSettings> getGlobalSettings() async {
    final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getGlobalSettings');
    return res == null ? const GlobalSettings() : GlobalSettings.fromMap(res);
  }

  Future<void> updateGlobalSettings(GlobalSettings settings) async {
    await _method.invokeMethod('updateGlobalSettings', settings.toMap());
  }

  Future<List<ScheduleRule>> getSchedules() async {
    final list = await _method.invokeMethod<List<dynamic>>('getSchedules');
    if (list == null) return [];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map(ScheduleRule.fromMap)
        .toList();
  }

  Future<int> saveSchedule(ScheduleRule rule) async {
    final id = await _method.invokeMethod<num>('saveSchedule', rule.toMap());
    return id?.toInt() ?? rule.id;
  }

  Future<void> deleteSchedule(int id) async {
    await _method.invokeMethod('deleteSchedule', id);
  }

  Future<List<AnnouncementRecord>> getAnnouncementHistory({int limit = 100}) async {
    final list = await _method.invokeMethod<List<dynamic>>(
      'getAnnouncementHistory',
      {'limit': limit},
    );
    if (list == null) return [];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map(AnnouncementRecord.fromMap)
        .toList();
  }

  Future<void> clearAnnouncementHistory() async {
    await _method.invokeMethod('clearAnnouncementHistory');
  }

  Future<void> clearAllData() async {
    await _method.invokeMethod('clearAllData');
  }

  Future<void> testAnnouncement([String? text]) async {
    await _method.invokeMethod('testAnnouncement', {'text': text});
  }

  Future<void> stopAnnouncement() async {
    await _method.invokeMethod('stopAnnouncement');
  }

  Future<void> clearQueue() async {
    await _method.invokeMethod('clearQueue');
  }

  Future<List<String>> getAvailableLanguages() async {
    final list = await _method.invokeMethod<List<dynamic>>('getAvailableLanguages');
    return list?.map((e) => e.toString()).toList() ?? ['en-US'];
  }

  Future<List<TtsVoiceOption>> getAvailableVoices({String? language}) async {
    final list = await _method.invokeMethod<List<dynamic>>(
      'getAvailableVoices',
      {'language': language},
    );
    if (list == null) return [];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map(TtsVoiceOption.fromMap)
        .where((v) => v.name.isNotEmpty)
        .toList();
  }

  Future<Map<String, dynamic>> getUpdatePrefs() async {
    final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getUpdatePrefs');
    if (res == null) return {};
    return Map<String, dynamic>.from(res);
  }

  Future<void> saveUpdatePrefs({
    String? etag,
    int? lastCheckedAt,
    String? cachedJson,
    String? skippedVersion,
  }) async {
    final args = <String, dynamic>{};
    if (etag != null) args['etag'] = etag;
    if (lastCheckedAt != null) args['lastCheckedAt'] = lastCheckedAt;
    if (cachedJson != null) args['cachedJson'] = cachedJson;
    if (skippedVersion != null) args['skippedVersion'] = skippedVersion;
    if (args.isNotEmpty) {
      await _method.invokeMethod('saveUpdatePrefs', args);
    }
  }

  Future<bool> canRequestPackageInstalls() async {
    return await _method.invokeMethod<bool>('canRequestPackageInstalls') ?? false;
  }

  Future<void> requestInstallPermission() async {
    await _method.invokeMethod('requestInstallPermission');
  }

  Future<bool> verifyApkSha256(String filePath, String expected) async {
    return await _method.invokeMethod<bool>('verifyApkSha256', {
          'filePath': filePath,
          'expected': expected,
        }) ??
        false;
  }

  Future<bool> installApk(String filePath) async {
    return await _method.invokeMethod<bool>('installApk', {
          'filePath': filePath,
        }) ??
        false;
  }

  Future<void> cleanupOldApks({String? keepFileName}) async {
    await _method.invokeMethod('cleanupOldApks', {'keepFileName': keepFileName});
  }

  Future<bool> consumeUpdateTrigger() async {
    return await _method.invokeMethod<bool>('consumeUpdateTrigger') ?? false;
  }

  Future<bool> isAddQuickTileSupported() async {
    return await _method.invokeMethod<bool>('isAddQuickTileSupported') ?? false;
  }

  Future<String> promptAddQuickTile() async {
    return await _method.invokeMethod<String>('promptAddQuickTile') ??
        'unsupported';
  }
}
