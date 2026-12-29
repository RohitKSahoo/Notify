import 'dart:convert';
import 'dart:typed_data';

class SystemStatus {
  final bool notificationListenerEnabled;
  final bool dndPolicyAccessGranted;
  final bool ignoringBatteryOptimizations;
  final bool postNotificationsGranted;
  final bool callScreeningRoleGranted;
  final bool readPhoneStateGranted;
  final bool readContactsGranted;
  final String ringerMode;
  final String dndMode;
  final String audioRoute;
  final int mediaVolumePercent;
  final int enabledAppCount;
  final bool isSpeaking;
  final int queueSize;
  final bool ttsReady;
  final Map<String, int> diagnostics;
  final String deviceInfo;
  final String appVersion;

  const SystemStatus({
    required this.notificationListenerEnabled,
    required this.dndPolicyAccessGranted,
    required this.ignoringBatteryOptimizations,
    this.postNotificationsGranted = true,
    this.callScreeningRoleGranted = false,
    this.readPhoneStateGranted = false,
    this.readContactsGranted = false,
    required this.ringerMode,
    required this.dndMode,
    required this.audioRoute,
    required this.mediaVolumePercent,
    required this.enabledAppCount,
    required this.isSpeaking,
    required this.queueSize,
    this.ttsReady = true,
    this.diagnostics = const {},
    this.deviceInfo = 'Android',
    this.appVersion = '1.0.0',
  });

  factory SystemStatus.empty() => const SystemStatus(
        notificationListenerEnabled: false,
        dndPolicyAccessGranted: false,
        ignoringBatteryOptimizations: false,
        ringerMode: 'normal',
        dndMode: 'off',
        audioRoute: 'speaker',
        mediaVolumePercent: 50,
        enabledAppCount: 0,
        isSpeaking: false,
        queueSize: 0,
      );

  factory SystemStatus.fromMap(Map<dynamic, dynamic> map) {
    return SystemStatus(
      notificationListenerEnabled: map['notificationListenerEnabled'] == true,
      dndPolicyAccessGranted: map['dndPolicyAccessGranted'] == true,
      ignoringBatteryOptimizations: map['ignoringBatteryOptimizations'] == true,
      postNotificationsGranted: map['postNotificationsGranted'] != false,
      callScreeningRoleGranted: map['callScreeningRoleGranted'] == true,
      readPhoneStateGranted: map['readPhoneStateGranted'] == true,
      readContactsGranted: map['readContactsGranted'] == true,
      ringerMode: (map['ringerMode'] as String?) ?? 'normal',
      dndMode: (map['dndMode'] as String?) ?? 'off',
      audioRoute: (map['audioRoute'] as String?) ?? 'speaker',
      mediaVolumePercent: (map['mediaVolumePercent'] as num?)?.toInt() ?? 0,
      enabledAppCount: (map['enabledAppCount'] as num?)?.toInt() ?? 0,
      isSpeaking: map['isSpeaking'] == true,
      queueSize: (map['queueSize'] as num?)?.toInt() ?? 0,
      ttsReady: map['ttsReady'] != false,
      diagnostics: (map['diagnostics'] as Map<dynamic, dynamic>?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          ) ??
          const {},
      deviceInfo: (map['deviceInfo'] as String?) ?? 'Android',
      appVersion: (map['appVersion'] as String?) ?? '1.0.0',
    );
  }
}

class TtsVoiceOption {
  final String name;
  final String locale;
  final int quality;
  final bool networkRequired;
  final String label;

  const TtsVoiceOption({
    required this.name,
    required this.locale,
    required this.quality,
    required this.networkRequired,
    required this.label,
  });

  factory TtsVoiceOption.fromMap(Map<dynamic, dynamic> map) {
    return TtsVoiceOption(
      name: (map['name'] as String?) ?? '',
      locale: (map['locale'] as String?) ?? '',
      quality: (map['quality'] as num?)?.toInt() ?? 0,
      networkRequired: map['networkRequired'] == true,
      label: (map['label'] as String?) ?? (map['name'] as String?) ?? '',
    );
  }
}

class GlobalSettings {
  final bool masterEnabled;
  final bool isPaused;
  final bool announceInSilent;
  final bool announceInDnd;
  final String defaultAnnouncementMode;
  final String speechLanguage;
  final String speechVoice;
  final double speechRate;
  final double speechPitch;
  final int maximumTextLength;
  final String bluetoothPreference;
  final int duplicateFilterDuration;
  final bool contentHistoryEnabled;
  final bool onboardingCompleted;
  final int pauseBetweenMs;
  final bool autoVolumeWhenMuted;
  final int autoVolumeLevel;
  final bool announceCalls;
  final bool announceCallerName;
  final bool onlyWhenLocked;
  final bool keepAliveEnabled;
  final bool includeAccountName;

  const GlobalSettings({
    this.masterEnabled = true,
    this.isPaused = false,
    this.announceInSilent = true,
    this.announceInDnd = true,
    this.defaultAnnouncementMode = 'app_title',
    this.speechLanguage = 'en-US',
    this.speechVoice = '',
    this.speechRate = 1.0,
    this.speechPitch = 1.0,
    this.maximumTextLength = 180,
    this.bluetoothPreference = 'any',
    this.duplicateFilterDuration = 10,
    this.contentHistoryEnabled = false,
    this.onboardingCompleted = false,
    this.pauseBetweenMs = 400,
    this.autoVolumeWhenMuted = false,
    this.autoVolumeLevel = 50,
    this.announceCalls = false,
    this.announceCallerName = true,
    this.onlyWhenLocked = true,
    this.keepAliveEnabled = true,
    this.includeAccountName = false,
  });

  factory GlobalSettings.fromMap(Map<dynamic, dynamic> map) {
    return GlobalSettings(
      masterEnabled: map['masterEnabled'] != false,
      isPaused: map['isPaused'] == true,
      announceInSilent: map['announceInSilent'] != false,
      announceInDnd: map['announceInDnd'] != false,
      defaultAnnouncementMode:
          (map['defaultAnnouncementMode'] as String?) ?? 'app_title',
      speechLanguage: (map['speechLanguage'] as String?) ?? 'en-US',
      speechVoice: (map['speechVoice'] as String?) ?? '',
      speechRate: (map['speechRate'] as num?)?.toDouble() ?? 1.0,
      speechPitch: (map['speechPitch'] as num?)?.toDouble() ?? 1.0,
      maximumTextLength: (map['maximumTextLength'] as num?)?.toInt() ?? 180,
      bluetoothPreference: (map['bluetoothPreference'] as String?) ?? 'any',
      duplicateFilterDuration:
          (map['duplicateFilterDuration'] as num?)?.toInt() ?? 10,
      contentHistoryEnabled: map['contentHistoryEnabled'] == true,
      onboardingCompleted: map['onboardingCompleted'] == true,
      pauseBetweenMs: (map['pauseBetweenMs'] as num?)?.toInt() ?? 400,
      autoVolumeWhenMuted: map['autoVolumeWhenMuted'] == true,
      autoVolumeLevel:
          ((map['autoVolumeLevel'] as num?)?.toInt() ?? 50).clamp(10, 100),
      announceCalls: map['announceCalls'] == true,
      announceCallerName: map['announceCallerName'] != false,
      onlyWhenLocked: map['onlyWhenLocked'] != false,
      keepAliveEnabled: map['keepAliveEnabled'] != false,
      includeAccountName: map['includeAccountName'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'masterEnabled': masterEnabled,
        'isPaused': isPaused,
        'announceInSilent': announceInSilent,
        'announceInDnd': announceInDnd,
        'defaultAnnouncementMode': defaultAnnouncementMode,
        'speechLanguage': speechLanguage,
        'speechVoice': speechVoice,
        'speechRate': speechRate,
        'speechPitch': speechPitch,
        'maximumTextLength': maximumTextLength,
        'bluetoothPreference': bluetoothPreference,
        'duplicateFilterDuration': duplicateFilterDuration,
        'contentHistoryEnabled': contentHistoryEnabled,
        'onboardingCompleted': onboardingCompleted,
        'pauseBetweenMs': pauseBetweenMs,
        'autoVolumeWhenMuted': autoVolumeWhenMuted,
        'autoVolumeLevel': autoVolumeLevel,
        'announceCalls': announceCalls,
        'announceCallerName': announceCallerName,
        'onlyWhenLocked': onlyWhenLocked,
        'keepAliveEnabled': keepAliveEnabled,
        'includeAccountName': includeAccountName,
      };

  GlobalSettings copyWith({
    bool? masterEnabled,
    bool? isPaused,
    bool? announceInSilent,
    bool? announceInDnd,
    String? defaultAnnouncementMode,
    String? speechLanguage,
    String? speechVoice,
    double? speechRate,
    double? speechPitch,
    int? maximumTextLength,
    String? bluetoothPreference,
    int? duplicateFilterDuration,
    bool? contentHistoryEnabled,
    bool? onboardingCompleted,
    int? pauseBetweenMs,
    bool? autoVolumeWhenMuted,
    int? autoVolumeLevel,
    bool? announceCalls,
    bool? announceCallerName,
    bool? onlyWhenLocked,
    bool? keepAliveEnabled,
    bool? includeAccountName,
  }) {
    return GlobalSettings(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      isPaused: isPaused ?? this.isPaused,
      announceInSilent: announceInSilent ?? this.announceInSilent,
      announceInDnd: announceInDnd ?? this.announceInDnd,
      defaultAnnouncementMode:
          defaultAnnouncementMode ?? this.defaultAnnouncementMode,
      speechLanguage: speechLanguage ?? this.speechLanguage,
      speechVoice: speechVoice ?? this.speechVoice,
      speechRate: speechRate ?? this.speechRate,
      speechPitch: speechPitch ?? this.speechPitch,
      maximumTextLength: maximumTextLength ?? this.maximumTextLength,
      bluetoothPreference: bluetoothPreference ?? this.bluetoothPreference,
      duplicateFilterDuration:
          duplicateFilterDuration ?? this.duplicateFilterDuration,
      contentHistoryEnabled:
          contentHistoryEnabled ?? this.contentHistoryEnabled,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      pauseBetweenMs: pauseBetweenMs ?? this.pauseBetweenMs,
      autoVolumeWhenMuted: autoVolumeWhenMuted ?? this.autoVolumeWhenMuted,
      autoVolumeLevel: autoVolumeLevel ?? this.autoVolumeLevel,
      announceCalls: announceCalls ?? this.announceCalls,
      announceCallerName: announceCallerName ?? this.announceCallerName,
      onlyWhenLocked: onlyWhenLocked ?? this.onlyWhenLocked,
      keepAliveEnabled: keepAliveEnabled ?? this.keepAliveEnabled,
      includeAccountName: includeAccountName ?? this.includeAccountName,
    );
  }
}

class AppConfig {
  final String packageName;
  final String applicationName;
  final bool isEnabled;
  final String announcementMode;
  final bool priority;
  final int maxLength;
  final String excludedCategories;
  final double speechRate;
  final double speechPitch;
  final String triggerMode;
  final String appCategory;
  final Uint8List? iconBytes;

  const AppConfig({
    required this.packageName,
    required this.applicationName,
    required this.isEnabled,
    required this.announcementMode,
    required this.priority,
    required this.maxLength,
    required this.excludedCategories,
    this.speechRate = 0.0,
    this.speechPitch = 0.0,
    this.triggerMode = 'inherit',
    this.appCategory = 'other',
    this.iconBytes,
  });

  factory AppConfig.fromMap(Map<dynamic, dynamic> map) {
    final iconBase64 = map['iconBase64'] as String? ?? '';
    Uint8List? bytes;
    if (iconBase64.isNotEmpty) {
      try {
        bytes = base64Decode(iconBase64);
      } catch (_) {}
    }
    return AppConfig(
      packageName: map['packageName'] as String? ?? '',
      applicationName: map['applicationName'] as String? ?? '',
      isEnabled: map['isEnabled'] == true,
      announcementMode: map['announcementMode'] as String? ?? 'default',
      priority: map['priority'] == true,
      maxLength: (map['maxLength'] as num?)?.toInt() ?? 0,
      excludedCategories: map['excludedCategories'] as String? ?? '',
      speechRate: (map['speechRate'] as num?)?.toDouble() ?? 0.0,
      speechPitch: (map['speechPitch'] as num?)?.toDouble() ?? 0.0,
      triggerMode: map['triggerMode'] as String? ?? 'inherit',
      appCategory: map['appCategory'] as String? ?? 'other',
      iconBytes: bytes,
    );
  }

  Map<String, dynamic> toMap() => {
        'packageName': packageName,
        'applicationName': applicationName,
        'isEnabled': isEnabled,
        'announcementMode': announcementMode,
        'priority': priority,
        'maxLength': maxLength,
        'excludedCategories': excludedCategories,
        'speechRate': speechRate,
        'speechPitch': speechPitch,
        'triggerMode': triggerMode,
      };

  AppConfig copyWith({
    bool? isEnabled,
    String? announcementMode,
    bool? priority,
    int? maxLength,
    String? excludedCategories,
    double? speechRate,
    double? speechPitch,
    String? triggerMode,
  }) {
    return AppConfig(
      packageName: packageName,
      applicationName: applicationName,
      isEnabled: isEnabled ?? this.isEnabled,
      announcementMode: announcementMode ?? this.announcementMode,
      priority: priority ?? this.priority,
      maxLength: maxLength ?? this.maxLength,
      excludedCategories: excludedCategories ?? this.excludedCategories,
      speechRate: speechRate ?? this.speechRate,
      speechPitch: speechPitch ?? this.speechPitch,
      triggerMode: triggerMode ?? this.triggerMode,
      appCategory: appCategory,
      iconBytes: iconBytes,
    );
  }
}

class ScheduleRule {
  final int id;
  final String name;
  final int startMinutes;
  final int endMinutes;
  final String daysOfWeek;
  final bool isEnabled;
  final String packageName;

  const ScheduleRule({
    required this.id,
    required this.name,
    required this.startMinutes,
    required this.endMinutes,
    required this.daysOfWeek,
    required this.isEnabled,
    this.packageName = '',
  });

  factory ScheduleRule.fromMap(Map<dynamic, dynamic> map) {
    return ScheduleRule(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: map['name'] as String? ?? 'Schedule',
      startMinutes: (map['startMinutes'] as num?)?.toInt() ?? 480,
      endMinutes: (map['endMinutes'] as num?)?.toInt() ?? 1020,
      daysOfWeek: map['daysOfWeek'] as String? ?? '1,2,3,4,5,6,7',
      isEnabled: map['isEnabled'] != false,
      packageName: map['packageName'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
        'daysOfWeek': daysOfWeek,
        'isEnabled': isEnabled,
        'packageName': packageName,
      };
}

class AnnouncementRecord {
  final int id;
  final String packageName;
  final String applicationName;
  final int timestamp;
  final String announcementMode;
  final String status;
  final String errorCode;
  final String? spokenText;

  const AnnouncementRecord({
    required this.id,
    required this.packageName,
    required this.applicationName,
    required this.timestamp,
    required this.announcementMode,
    required this.status,
    required this.errorCode,
    this.spokenText,
  });

  factory AnnouncementRecord.fromMap(Map<dynamic, dynamic> map) {
    return AnnouncementRecord(
      id: (map['id'] as num?)?.toInt() ?? 0,
      packageName: map['packageName'] as String? ?? '',
      applicationName: map['applicationName'] as String? ?? '',
      timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
      announcementMode: map['announcementMode'] as String? ?? '',
      status: map['status'] as String? ?? '',
      errorCode: map['errorCode'] as String? ?? '',
      spokenText: map['spokenText'] as String?,
    );
  }
}

String formatAnnouncementModeLabel(String mode) {
  switch (mode) {
    case 'default':
      return 'Default';
    case 'app_only':
      return 'App Name Only';
    case 'app_title':
      return 'App + Title';
    case 'full':
      return 'Full Content';
    case 'disabled':
      return 'Disabled';
    case 'test':
      return 'Test';
    case 'call':
      return 'Incoming Call';
    default:
      return mode;
  }
}

String formatTriggerModeLabel(String mode) {
  switch (mode) {
    case 'inherit':
      return 'Global Default';
    case 'headphones_only':
      return 'Headphones / BT';
    case 'locked_only':
      return 'Locked Only';
    case 'always':
      return 'Always';
    default:
      return mode;
  }
}

String formatAppCategoryLabel(String category) {
  switch (category) {
    case 'social':
      return 'Social & Chat';
    case 'email':
      return 'Email';
    case 'finance':
      return 'Finance';
    case 'shopping':
      return 'Shopping';
    case 'media':
      return 'Media';
    case 'productivity':
      return 'Work & Tools';
    case 'games':
      return 'Games';
    default:
      return 'Other';
  }
}

String formatMinutesOfDay(int minutes) {
  final h = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final period = h >= 12 ? 'PM' : 'AM';
  final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
  return '$h12:${m.toString().padLeft(2, '0')} $period';
}
