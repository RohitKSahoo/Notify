import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notify/main.dart';
import 'package:notify/models/models.dart';
import 'package:notify/services/update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.notify/methods');
  bool onboardingCompleted = true;

  setUp(() {
    onboardingCompleted = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getGlobalSettings':
          return GlobalSettings(onboardingCompleted: onboardingCompleted).toMap();
        case 'getSystemStatus':
          return {
            'notificationListenerEnabled': true,
            'dndPolicyAccessGranted': false,
            'ignoringBatteryOptimizations': true,
            'postNotificationsGranted': true,
            'ringerMode': 'silent',
            'dndMode': 'off',
            'audioRoute': 'bluetooth',
            'mediaVolumePercent': 60,
            'enabledAppCount': 2,
            'isSpeaking': false,
            'queueSize': 0,
            'ttsReady': true,
            'diagnostics': {
              'detected': 5,
              'spoken': 3,
              'filtered': 2,
              'ttsErrors': 0,
              'audioFocusFailures': 0,
            },
          };
        case 'getAnnouncementHistory':
          return <dynamic>[];
        case 'getInstalledApplications':
          return [
            {
              'packageName': 'com.whatsapp',
              'applicationName': 'WhatsApp',
              'isEnabled': true,
              'announcementMode': 'full',
              'priority': true,
              'maxLength': 0,
              'excludedCategories': '',
              'speechRate': 0.0,
              'speechPitch': 0.0,
              'iconBase64': '',
            },
          ];
        case 'getSchedules':
          return <dynamic>[];
        case 'getAvailableLanguages':
          return ['en-US'];
        case 'getAvailableVoices':
          return <dynamic>[];
        case 'getUpdatePrefs':
          return <String, dynamic>{
            'versionName': '1.0.0',
            'supportedAbis': ['arm64-v8a'],
            'cacheDir': '',
            'etag': '"abc"',
            'lastCheckedAt': DateTime.now().millisecondsSinceEpoch,
            'cachedJson': '{"tag_name":"v1.0.0","assets":[]}',
            'skippedVersion': '',
          };
        case 'saveUpdatePrefs':
        case 'cleanupOldApks':
          return true;
        case 'consumeUpdateTrigger':
          return false;
        case 'consumeDashboardIntro':
          return true;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('model helpers format modes and times correctly', () {
    expect(formatAnnouncementModeLabel('app_only'), 'App Name Only');
    expect(formatAnnouncementModeLabel('app_title'), 'App + Title');
    expect(formatAnnouncementModeLabel('full'), 'Full Content');
    expect(formatAnnouncementModeLabel('call'), 'Incoming Call');
    const defaults = GlobalSettings();
    expect(defaults.onlyWhenLocked, isTrue);
    expect(defaults.keepAliveEnabled, isTrue);
    expect(defaults.copyWith(onlyWhenLocked: false).onlyWhenLocked, isFalse);
    expect(formatMinutesOfDay(0), '12:00 AM');
    expect(formatMinutesOfDay(8 * 60 + 5), '8:05 AM');
    expect(formatMinutesOfDay(22 * 60 + 30), '10:30 PM');
  });

  testWidgets('renders Dashboard, Apps, History, and Settings tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(const NotifyVoiceApp());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // Tap to skip the splash overlay, then let fade-out finish.
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 1800));

    expect(find.text('Notify.'), findsOneWidget);
    expect(find.text('Announcements Enabled'), findsOneWidget);
    expect(find.text('2 Apps'), findsOneWidget);

    await tester.tap(find.text('2 Apps'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Added Apps'), findsOneWidget);
    expect(find.text('Browse All'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(
      find.text('Detected'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Detected'), findsOneWidget);

    // Scrolling upward brings the floating dock back into view.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 150));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Apps'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('WhatsApp'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('0 local entries'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Announcement'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Automation'), findsOneWidget);
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('System & Troubleshooting'), findsOneWidget);

    await tester.tap(find.text('System & Troubleshooting'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('OEM Autostart & App Battery'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('More Apps by Rohit K Sahoo'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Report a Bug'), findsOneWidget);
    expect(find.text('More Apps by Rohit K Sahoo'), findsOneWidget);

    await tester.ensureVisible(find.text('Automation'));
    await tester.pump();
    await tester.tap(find.text('Automation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Trigger Mode'), findsOneWidget);
    expect(find.text('Locked Only'), findsOneWidget);
    expect(find.text('Audio / BT'), findsOneWidget);
    expect(find.text('Always'), findsOneWidget);
    expect(
      find.text(
        'Announces only when your phone is locked, always bypassing Silent and DND.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('renders Onboarding when not yet completed',
      (WidgetTester tester) async {
    onboardingCompleted = false;
    await tester.pumpWidget(const NotifyVoiceApp());
    await tester.pump();
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Welcome to Notify'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(FilledButton),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(FilledButton), findsOneWidget);
  });

  test('UpdateService SemVer, ABI selection, and SHA-256 parsing', () {
    expect(UpdateService.isNewerVersion('1.0.0', '1.0.1'), isTrue);
    expect(UpdateService.isNewerVersion('1.0.0', 'v1.2.0'), isTrue);
    expect(UpdateService.isNewerVersion('1.2.0', '1.0.9'), isFalse);
    expect(UpdateService.isNewerVersion('1.2.0-beta.1', '1.2.0'), isTrue);
    expect(UpdateService.isNewerVersion('1.2.0', '1.2.0-beta.1'), isFalse);
    expect(UpdateService.isNewerVersion('1.0.0', 'invalid-tag'), isFalse);

    final assets = [
      {'name': 'Notify-armeabi-v7a.apk', 'browser_download_url': 'https://x/v7a'},
      {'name': 'Notify-arm64-v8a.apk', 'browser_download_url': 'https://x/arm64'},
      {'name': 'Notify-universal.apk', 'browser_download_url': 'https://x/uni'},
    ];
    expect(
      UpdateService.selectBestApkAsset(assets, ['arm64-v8a', 'armeabi-v7a'])?['name'],
      'Notify-arm64-v8a.apk',
    );
    expect(
      UpdateService.selectBestApkAsset(assets, ['riscv64'])?['name'],
      'Notify-universal.apk',
    );

    const hash = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    expect(
      UpdateService.extractExpectedSha256({'digest': 'sha256:$hash'}),
      hash,
    );
  });
}
