import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../theme/notify_theme.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onCompleted;

  const OnboardingScreen({super.key, required this.onCompleted});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  SystemStatus _status = SystemStatus.empty();
  bool _saving = false;
  int _expandedIndex = 1; // Default expand Notification Listener Access.

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    final status = await NativeBridge.instance.getSystemStatus();
    if (mounted) {
      setState(() => _status = status);
    }
  }

  Future<void> _finishOnboarding() async {
    setState(() => _saving = true);
    final current = await NativeBridge.instance.getGlobalSettings();
    await NativeBridge.instance.updateGlobalSettings(
      current.copyWith(onboardingCompleted: true),
    );
    if (mounted) {
      setState(() => _saving = false);
      widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = <_ExpandableItem>[
      const _ExpandableItem(
        icon: Icons.shield_outlined,
        title: 'Privacy First',
        subtitle:
            'No cloud, no accounts, no analytics. Notification content never leaves your phone, and content history is off by default.',
        badge: 'Local',
        granted: true,
      ),
      _ExpandableItem(
        icon: Icons.notifications_active_outlined,
        title: 'Notification Listener Access',
        subtitle:
            'Required to detect incoming notifications from the apps you select.',
        badge: _status.notificationListenerEnabled ? 'Granted' : 'Needed',
        granted: _status.notificationListenerEnabled,
        actionLabel: 'Grant Access',
        onAction: () =>
            NativeBridge.instance.openNotificationListenerSettings(),
      ),
      _ExpandableItem(
        icon: Icons.do_not_disturb_on_outlined,
        title: 'Do Not Disturb Policy Access (Optional)',
        subtitle:
            'Helps detect DND state. Note: Android may still restrict audio depending on device policy.',
        badge: _status.dndPolicyAccessGranted ? 'Granted' : 'Optional',
        granted: _status.dndPolicyAccessGranted,
        actionLabel: 'Open Settings',
        onAction: () => NativeBridge.instance.openDndPolicySettings(),
      ),
      if (!_status.postNotificationsGranted)
        _ExpandableItem(
          icon: Icons.mark_chat_unread_outlined,
          title: 'App Notification Permission',
          subtitle:
              'Allows Notify to show service status notifications on Android 13+.',
          badge: 'Needed',
          granted: false,
          actionLabel: 'Allow',
          onAction: () async {
            await NativeBridge.instance.requestPostNotificationsPermission();
            _refreshStatus();
          },
        ),
    ];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(
                style: NotifyTheme.serifHeading.copyWith(
                  fontSize: 28,
                  color: NotifyTheme.textPrimary,
                ),
                children: const [
                  TextSpan(text: 'Welcome to '),
                  TextSpan(
                    text: 'Notify',
                    style: TextStyle(color: NotifyTheme.coral),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            const Text(
              'Hear important notifications spoken aloud, even in Silent or Do Not Disturb mode, processed locally on your device.',
              style: TextStyle(color: NotifyTheme.textMuted, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: NotifyTheme.surfaceDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: NotifyTheme.borderDark),
              ),
              child: Column(
                children: List.generate(items.length, (i) {
                  final item = items[i];
                  final expanded = _expandedIndex == i;
                  return Column(
                    children: [
                      if (i > 0) const Divider(height: 1),
                      InkWell(
                        borderRadius: BorderRadius.vertical(
                          top: i == 0 ? const Radius.circular(16) : Radius.zero,
                          bottom: i == items.length - 1
                              ? const Radius.circular(16)
                              : Radius.zero,
                        ),
                        onTap: () => setState(
                          () => _expandedIndex = expanded ? -1 : i,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    item.granted
                                        ? Icons.check_circle
                                        : item.icon,
                                    size: 20,
                                    color: item.granted
                                        ? NotifyTheme.coral
                                        : NotifyTheme.textMuted,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: NotifyTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item.granted
                                          ? NotifyTheme.coral
                                              .withValues(alpha: 0.16)
                                          : NotifyTheme.surfaceElevated,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: item.granted
                                            ? NotifyTheme.coral
                                                .withValues(alpha: 0.5)
                                            : NotifyTheme.borderDark,
                                      ),
                                    ),
                                    child: Text(
                                      item.badge,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: item.granted
                                            ? NotifyTheme.coral
                                            : NotifyTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  AnimatedRotation(
                                    turns: expanded ? 0.5 : 0.0,
                                    duration: const Duration(milliseconds: 200),
                                    child: const Icon(
                                      Icons.expand_more,
                                      size: 20,
                                      color: NotifyTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: expanded
                                    ? Padding(
                                        padding: const EdgeInsets.only(
                                          top: 10,
                                          left: 32,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.subtitle,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: NotifyTheme.textMuted,
                                                height: 1.4,
                                              ),
                                            ),
                                            if (!item.granted &&
                                                item.actionLabel != null &&
                                                item.onAction != null) ...[
                                              const SizedBox(height: 8),
                                              TextButton(
                                                onPressed: item.onAction,
                                                style: TextButton.styleFrom(
                                                  padding: EdgeInsets.zero,
                                                  minimumSize: const Size(0, 32),
                                                  tapTargetSize:
                                                      MaterialTapTargetSize
                                                          .shrinkWrap,
                                                ),
                                                child: Text(item.actionLabel!),
                                              ),
                                            ],
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () => NativeBridge.instance.testAnnouncement(
                'Notify is ready to announce your notifications.',
              ),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('Test Announcement Engine'),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving ? null : _finishOnboarding,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  _status.notificationListenerEnabled
                      ? 'Continue to Dashboard'
                      : 'Continue (Grant Access Later)',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'made by ',
                  style: TextStyle(
                    fontSize: 12,
                    color: NotifyTheme.textMuted,
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => NativeBridge.instance
                      .openUrl('https://github.com/RohitKSahoo'),
                  child: const Text(
                    'rohitksahoo',
                    style: TextStyle(
                      fontSize: 12,
                      color: NotifyTheme.coral,
                      decoration: TextDecoration.underline,
                      decorationColor: NotifyTheme.coral,
                    ),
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

class _ExpandableItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final bool granted;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _ExpandableItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.granted,
    this.actionLabel,
    this.onAction,
  });
}
