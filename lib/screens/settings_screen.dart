import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../services/update_service.dart';
import '../theme/notify_theme.dart';
import '../widgets/update_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  GlobalSettings _settings = const GlobalSettings();
  SystemStatus _status = SystemStatus.empty();
  List<ScheduleRule> _schedules = [];
  List<String> _languages = ['en-US'];
  List<TtsVoiceOption> _voices = [];
  bool _loading = true;
  bool _checkingUpdate = false;
  bool _addQuickTileSupported = false;
  int _expandedIndex = -1;
  bool _isPreviewing = false;
  late final AnimationController _previewCtrl;
  StreamSubscription<Map<dynamic, dynamic>>? _eventSub;
  Timer? _previewTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _previewCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _eventSub = NativeBridge.instance.events.listen((event) {
      if (_isPreviewing && event['isSpeaking'] == false) {
        _stopPreviewAnim();
      }
    });
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _previewTimer?.cancel();
    _eventSub?.cancel();
    _previewCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  void _stopPreviewAnim() {
    _previewTimer?.cancel();
    if (!mounted) return;
    _previewCtrl.stop();
    _previewCtrl.value = 0.0;
    setState(() => _isPreviewing = false);
  }

  void _triggerPreview() {
    HapticFeedback.mediumImpact();
    _previewTimer?.cancel();
    setState(() => _isPreviewing = true);
    _previewCtrl.repeat(reverse: true);
    NativeBridge.instance.testAnnouncement(
      'Hello! This is how Notify will announce your notifications.',
    );
    _previewTimer = Timer(const Duration(milliseconds: 3600), _stopPreviewAnim);
  }

  Future<void> _load() async {
    final settings = await NativeBridge.instance.getGlobalSettings();
    final results = await Future.wait([
      NativeBridge.instance.getSystemStatus(),
      NativeBridge.instance.getSchedules(),
      NativeBridge.instance.getAvailableLanguages(),
      NativeBridge.instance.getAvailableVoices(language: settings.speechLanguage),
      NativeBridge.instance.isAddQuickTileSupported(),
    ]);
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _status = results[0] as SystemStatus;
      _schedules = (results[1] as List<ScheduleRule>)
          .where((s) => s.packageName.isEmpty)
          .toList();
      _languages = results[2] as List<String>;
      if (!_languages.contains(_settings.speechLanguage)) {
        _languages = [_settings.speechLanguage, ..._languages];
      }
      _voices = results[3] as List<TtsVoiceOption>;
      _addQuickTileSupported = results[4] as bool;
      _loading = false;
    });
  }

  Future<void> _refreshVoices(String language) async {
    final voices = await NativeBridge.instance.getAvailableVoices(language: language);
    if (!mounted) return;
    setState(() => _voices = voices);
  }

  Future<void> _update(GlobalSettings updated) async {
    setState(() => _settings = updated);
    await NativeBridge.instance.updateGlobalSettings(updated);
  }

  Future<void> _addSchedule() async {
    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Schedule Start Time',
    );
    if (start == null || !mounted) return;
    final end = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 22, minute: 0),
      helpText: 'Schedule End Time',
    );
    if (end == null || !mounted) return;

    final rule = ScheduleRule(
      id: 0,
      name: 'Active Window',
      startMinutes: start.hour * 60 + start.minute,
      endMinutes: end.hour * 60 + end.minute,
      daysOfWeek: '1,2,3,4,5,6,7',
      isEnabled: true,
    );
    await NativeBridge.instance.saveSchedule(rule);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final sections = [
      (
        icon: Icons.record_voice_over_outlined,
        title: 'Announcement',
        subtitle:
            '${formatAnnouncementModeLabel(_settings.defaultAnnouncementMode)} • ${_settings.speechRate.toStringAsFixed(1)}x',
        body: _buildAnnouncementSection(),
      ),
      (
        icon: Icons.volume_up_outlined,
        title: 'Audio',
        subtitle: _settings.autoVolumeWhenMuted
            ? 'Auto-volume on when muted'
            : 'Output & volume behaviour',
        body: _buildAudioSection(),
      ),
      (
        icon: Icons.auto_awesome_outlined,
        title: 'Automation',
        subtitle: _settings.onlyWhenLocked
            ? 'Locked only (bypasses Silent & DND)'
            : 'Silent, DND, calls & schedules',
        body: _buildAutomationSection(),
      ),
      (
        icon: Icons.shield_outlined,
        title: 'Privacy',
        subtitle: _settings.contentHistoryEnabled
            ? 'Spoken text history enabled'
            : 'Local only • Content history off',
        body: _buildPrivacySection(),
      ),
      (
        icon: Icons.build_outlined,
        title: 'System & Troubleshooting',
        subtitle: _status.notificationListenerEnabled
            ? 'Permissions & OEM background setup'
            : 'Notification Access needed',
        body: _buildSystemSection(),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Material(
          color: NotifyTheme.surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: NotifyTheme.borderDark),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: List.generate(sections.length, (i) {
              final sec = sections[i];
              final expanded = _expandedIndex == i;
              return Column(
                children: [
                  if (i > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () => setState(
                      () => _expandedIndex = expanded ? -1 : i,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            sec.icon,
                            size: 20,
                            color: expanded
                                ? NotifyTheme.coral
                                : NotifyTheme.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sec.title,
                                  style: NotifyTheme.serifHeading.copyWith(
                                    fontSize: 18,
                                    color: expanded
                                        ? NotifyTheme.coral
                                        : NotifyTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  sec.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: NotifyTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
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
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: expanded
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            child: sec.body,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: NotifyTheme.surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: NotifyTheme.borderDark),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              NativeBridge.instance.openUrl('https://rstore-three.vercel.app/');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: NotifyTheme.coral.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.explore_outlined,
                      size: 20,
                      color: NotifyTheme.coral,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'More Apps by Rohit K Sahoo',
                          style: NotifyTheme.serifHeading.copyWith(
                            fontSize: 16.5,
                            color: NotifyTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Discover & download other projects on RStore',
                          style: TextStyle(
                            fontSize: 12,
                            color: NotifyTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: NotifyTheme.coral,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementSection() {
    final currentVoice = _voices.any((v) => v.name == _settings.speechVoice)
        ? _settings.speechVoice
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _NotifyDropdown<String>(
                label: 'Default Mode',
                value: _settings.defaultAnnouncementMode,
                options: const [
                  _DropdownOption(value: 'app_only', label: 'App Name Only'),
                  _DropdownOption(value: 'app_title', label: 'App + Title'),
                  _DropdownOption(value: 'full', label: 'Full Content'),
                ],
                onChanged: (val) =>
                    _update(_settings.copyWith(defaultAnnouncementMode: val)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _NotifyDropdown<String>(
                label: 'Language',
                value: _settings.speechLanguage,
                options: _languages
                    .map((l) => _DropdownOption(value: l, label: l))
                    .toList(),
                onChanged: (val) {
                  _update(
                    _settings.copyWith(speechLanguage: val, speechVoice: ''),
                  );
                  _refreshVoices(val);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _NotifyDropdown<String>(
                label: 'Speech Voice',
                value: currentVoice,
                options: [
                  const _DropdownOption(value: '', label: 'System Default'),
                  ..._voices.map(
                    (v) => _DropdownOption(value: v.name, label: v.label),
                  ),
                ],
                onChanged: (val) =>
                    _update(_settings.copyWith(speechVoice: val)),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _triggerPreview,
                icon: ScaleTransition(
                  scale: Tween<double>(begin: 1.0, end: 1.24).animate(
                    CurvedAnimation(
                      parent: _previewCtrl,
                      curve: Curves.easeInOut,
                    ),
                  ),
                  child: Icon(
                    _isPreviewing
                        ? Icons.graphic_eq_rounded
                        : Icons.volume_up_rounded,
                    size: 18,
                    color: NotifyTheme.coral,
                  ),
                ),
                label: const Text('Preview'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: NotifyTheme.surfaceElevated,
                  foregroundColor: NotifyTheme.textPrimary,
                  side: BorderSide(
                    color: _isPreviewing
                        ? NotifyTheme.coral.withValues(alpha: 0.7)
                        : NotifyTheme.borderDark,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Speech Speed: ${_settings.speechRate.toStringAsFixed(1)}x'),
        Slider(
          min: 0.5,
          max: 2.0,
          divisions: 15,
          value: _settings.speechRate.clamp(0.5, 2.0),
          onChanged: (val) => _update(_settings.copyWith(speechRate: val)),
        ),
        Text('Speech Pitch: ${_settings.speechPitch.toStringAsFixed(1)}'),
        Slider(
          min: 0.5,
          max: 2.0,
          divisions: 15,
          value: _settings.speechPitch.clamp(0.5, 2.0),
          onChanged: (val) => _update(_settings.copyWith(speechPitch: val)),
        ),
        Text('Maximum Text Length: ${_settings.maximumTextLength} chars'),
        Slider(
          min: 60,
          max: 400,
          divisions: 17,
          value: _settings.maximumTextLength.toDouble().clamp(60, 400),
          onChanged: (val) =>
              _update(_settings.copyWith(maximumTextLength: val.round())),
        ),
        Text('Duplicate Filter Window: ${_settings.duplicateFilterDuration}s'),
        Slider(
          min: 0,
          max: 60,
          divisions: 12,
          value: _settings.duplicateFilterDuration.toDouble().clamp(0, 60),
          onChanged: (val) =>
              _update(_settings.copyWith(duplicateFilterDuration: val.round())),
        ),
      ],
    );
  }

  Widget _buildAudioSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _NotifyDropdown<String>(
          label: 'Audio Output Preference',
          value: _settings.bluetoothPreference,
          options: const [
            _DropdownOption(
              value: 'any',
              label: 'Any Available Output (Speaker / Headphones)',
            ),
            _DropdownOption(
              value: 'prefer_bluetooth',
              label: 'Prefer Connected Bluetooth',
            ),
            _DropdownOption(
              value: 'private_only',
              label: 'Only When Headphones / Bluetooth Connected',
            ),
          ],
          onChanged: (val) =>
              _update(_settings.copyWith(bluetoothPreference: val)),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Temporarily Raise Media Volume When Muted'),
          subtitle: Text(
            'Raises media volume to ${_settings.autoVolumeLevel}% during announcements and restores it to 0 afterward.',
          ),
          value: _settings.autoVolumeWhenMuted,
          onChanged: (val) =>
              _update(_settings.copyWith(autoVolumeWhenMuted: val)),
        ),
        if (_settings.autoVolumeWhenMuted) ...[
          const SizedBox(height: 4),
          Slider(
            value: _settings.autoVolumeLevel.toDouble().clamp(10, 100),
            min: 10,
            max: 100,
            divisions: 18,
            onChanged: (v) => setState(
              () => _settings = _settings.copyWith(autoVolumeLevel: v.round()),
            ),
            onChangeEnd: (v) =>
                _update(_settings.copyWith(autoVolumeLevel: v.round())),
          ),
        ],
      ],
    );
  }

  Widget _buildAutomationSection() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Only Announce When Locked'),
          subtitle: const Text(
            'Announces only while phone is locked, always bypassing Silent and DND.',
          ),
          value: _settings.onlyWhenLocked,
          onChanged: (val) => _update(_settings.copyWith(onlyWhenLocked: val)),
        ),
        if (!_settings.onlyWhenLocked) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Announce in Silent / Vibrate Mode'),
            value: _settings.announceInSilent,
            onChanged: (val) =>
                _update(_settings.copyWith(announceInSilent: val)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Attempt Announcements in Do Not Disturb'),
            subtitle: const Text(
              'Android system and OEM policies may still suppress audio during strict DND.',
            ),
            value: _settings.announceInDnd,
            onChanged: (val) => _update(_settings.copyWith(announceInDnd: val)),
          ),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Announce Incoming VoIP Calls'),
          subtitle: Text(
            _status.dndPolicyAccessGranted
                ? 'WhatsApp, Instagram, Telegram & more — ducks ringtone 50% and repeats until answered.'
                : 'Works best with Do Not Disturb Policy Access to duck the ringtone by 50%.',
          ),
          value: _settings.announceCalls,
          onChanged: (val) async {
            await _update(_settings.copyWith(announceCalls: val));
            if (val && !_status.dndPolicyAccessGranted) {
              await NativeBridge.instance.openDndPolicySettings();
            }
          },
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: _settings.announceCalls
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Announce Caller Name'),
                      subtitle: const Text(
                        'When off, announces call type without speaking the caller name.',
                      ),
                      value: _settings.announceCallerName,
                      onChanged: (val) =>
                          _update(_settings.copyWith(announceCallerName: val)),
                    ),
                    if (!_status.dndPolicyAccessGranted)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () =>
                              NativeBridge.instance.openDndPolicySettings(),
                          icon: const Icon(Icons.volume_down_outlined),
                          label: const Text('Grant DND Access for Ringtone Ducking'),
                        ),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text('Schedules', style: theme.textTheme.titleSmall),
            const Spacer(),
            TextButton.icon(
              onPressed: _addSchedule,
              icon: const Icon(Icons.add),
              label: const Text('Add Window'),
            ),
          ],
        ),
        if (_schedules.isEmpty)
          Text(
            'No active schedules configured (announcements active 24/7).',
            style: theme.textTheme.bodySmall,
          )
        else
          ..._schedules.map(
            (s) => Card(
              child: ListTile(
                title: Text(
                  '${formatMinutesOfDay(s.startMinutes)} – ${formatMinutesOfDay(s.endMinutes)}',
                ),
                subtitle: Text(s.name),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: s.isEnabled,
                      onChanged: (val) async {
                        await NativeBridge.instance.saveSchedule(
                          ScheduleRule(
                            id: s.id,
                            name: s.name,
                            startMinutes: s.startMinutes,
                            endMinutes: s.endMinutes,
                            daysOfWeek: s.daysOfWeek,
                            isEnabled: val,
                          ),
                        );
                        _load();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await NativeBridge.instance.deleteSchedule(s.id);
                        _load();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPrivacySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Store Spoken Text in Local History'),
          subtitle: const Text(
            'Off by default. All data remains strictly on this device.',
          ),
          value: _settings.contentHistoryEnabled,
          onChanged: (val) =>
              _update(_settings.copyWith(contentHistoryEnabled: val)),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            await NativeBridge.instance.clearAllData();
            _load();
            if (mounted) {
              messenger.showSnackBar(
                const SnackBar(content: Text('Local data cleared.')),
              );
            }
          },
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Clear All Stored Data'),
        ),
      ],
    );
  }

  Widget _buildSystemSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Notification Listener Access'),
          subtitle: Text(
            _status.notificationListenerEnabled ? 'Granted' : 'Not granted',
          ),
          trailing: TextButton(
            onPressed: () =>
                NativeBridge.instance.openNotificationListenerSettings(),
            child: const Text('Open'),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Do Not Disturb Policy Access'),
          subtitle: Text(
            _status.dndPolicyAccessGranted ? 'Granted' : 'Not granted',
          ),
          trailing: TextButton(
            onPressed: () => NativeBridge.instance.openDndPolicySettings(),
            child: const Text('Open'),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('App Notification Permission'),
          subtitle: Text(
            _status.postNotificationsGranted ? 'Granted' : 'Not granted',
          ),
          trailing: TextButton(
            onPressed: _status.postNotificationsGranted
                ? null
                : () async {
                    await NativeBridge.instance
                        .requestPostNotificationsPermission();
                    _load();
                  },
            child: Text(_status.postNotificationsGranted ? 'Granted' : 'Grant'),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Battery Optimization'),
          subtitle: Text(
            _status.ignoringBatteryOptimizations
                ? 'Unrestricted'
                : 'Optimized (may restrict background listener on some OEMs)',
          ),
          trailing: TextButton(
            onPressed: () =>
                NativeBridge.instance.openBatteryOptimizationSettings(),
            child: const Text('Settings'),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Keep Alive in Background'),
          subtitle: const Text(
            'Runs a silent foreground listener to survive Recents swipe on Xiaomi, OnePlus, Oppo, and Samsung.',
          ),
          value: _settings.keepAliveEnabled,
          onChanged: (val) =>
              _update(_settings.copyWith(keepAliveEnabled: val)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('OEM Autostart & App Battery'),
          subtitle: const Text(
            'Open manufacturer background/autostart settings directly.',
          ),
          trailing: TextButton(
            onPressed: () => NativeBridge.instance.openOemAutostartSettings(),
            child: const Text('Open'),
          ),
        ),
        if (_addQuickTileSupported)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Quick Settings Tile'),
            subtitle: const Text(
              'Pin a Notify toggle to your Android Quick Settings shade.',
            ),
            trailing: TextButton(
              onPressed: _pinQuickSettingsTile,
              child: const Text('Pin'),
            ),
          ),
        const ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('OEM Background Troubleshooting'),
          subtitle: Text('Samsung, Xiaomi, OnePlus background guidance'),
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                '• Stock Android / Pixel: Set Battery usage to Unrestricted.\n'
                '• Samsung One UI: Disable "Put unused apps to sleep" for Notify.\n'
                '• Xiaomi HyperOS: Enable Autostart and set Battery saver to No restrictions.\n'
                '• OnePlus OxygenOS: Enable Allow background activity in App battery management.',
              ),
            ),
          ],
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Check for Updates'),
          subtitle: Text('Current version v${_status.appVersion}'),
          trailing: _checkingUpdate
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : TextButton(
                  onPressed: _checkUpdatesManually,
                  child: const Text('Check'),
                ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Report a Bug'),
          subtitle: const Text(
            'Opens GitHub Issues with pre-filled non-PII device diagnostics.',
          ),
          trailing: TextButton.icon(
            onPressed: _reportBug,
            icon: const Icon(Icons.bug_report_outlined, size: 18),
            label: const Text('Report'),
          ),
        ),
      ],
    );
  }

  Future<void> _pinQuickSettingsTile() async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await NativeBridge.instance.promptAddQuickTile();
    if (!mounted) return;
    final msg = switch (result) {
      'added' => 'Notify Quick Settings tile added.',
      'already_added' => 'Notify tile is already in Quick Settings.',
      'not_added' => 'Quick Settings tile was not added.',
      _ => 'Quick Settings tile pinning requires Android 13 or newer.',
    };
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _reportBug() async {
    final diag = _status.diagnostics;
    final body = [
      '### Describe the bug',
      '',
      '### Steps to reproduce',
      '1. ',
      '2. ',
      '',
      '### Expected behaviour',
      '',
      '---',
      '**Diagnostics (no notification content or PII):**',
      '- App Version: ${_status.appVersion}',
      '- Device: ${_status.deviceInfo}',
      '- Listener Enabled: ${_status.notificationListenerEnabled}',
      '- DND Policy Granted: ${_status.dndPolicyAccessGranted}',
      '- Battery Unrestricted: ${_status.ignoringBatteryOptimizations}',
      '- TTS Ready: ${_status.ttsReady}',
      '- Only When Locked: ${_settings.onlyWhenLocked}',
      '- Keep Alive Enabled: ${_settings.keepAliveEnabled}',
      '- Counters: detected=${diag['detected'] ?? 0}, spoken=${diag['spoken'] ?? 0}, filtered=${diag['filtered'] ?? 0}, ttsErrors=${diag['ttsErrors'] ?? 0}',
    ].join('\n');

    final uri = Uri.https('github.com', '/RohitKSahoo/Notify/issues/new', {
      'title': '[Bug] ',
      'body': body,
    });
    await NativeBridge.instance.openUrl(uri.toString());
  }

  Future<void> _checkUpdatesManually() async {
    setState(() => _checkingUpdate = true);
    final info = await UpdateService.instance.checkForUpdates(force: true);
    if (!mounted) return;
    setState(() => _checkingUpdate = false);
    if (info.hasUpdate) {
      await showUpdateDialog(context, info);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Notify is up to date (v${_status.appVersion}).'),
        ),
      );
    }
  }
}

class _DropdownOption<T> {
  final T value;
  final String label;

  const _DropdownOption({required this.value, required this.label});
}

class _NotifyDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<_DropdownOption<T>> options;
  final ValueChanged<T> onChanged;

  const _NotifyDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selectedLabel = options
            .where((o) => o.value == value)
            .map((o) => o.label)
            .firstOrNull ??
        '';
    return LayoutBuilder(
      builder: (context, constraints) => MenuAnchor(
        alignmentOffset: const Offset(0, 6),
        style: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(
            NotifyTheme.surfaceElevated,
          ),
          elevation: const WidgetStatePropertyAll(8),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 6),
          ),
          maximumSize: WidgetStatePropertyAll(
            Size(constraints.maxWidth, 260),
          ),
          minimumSize: WidgetStatePropertyAll(
            Size(constraints.maxWidth, 0),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: NotifyTheme.borderDark),
            ),
          ),
        ),
        menuChildren: options.map((opt) {
          final selected = opt.value == value;
          return MenuItemButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              onChanged(opt.value);
            },
            style: ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(
                selected
                    ? NotifyTheme.coral.withValues(alpha: 0.14)
                    : Colors.transparent,
              ),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
            trailingIcon: selected
                ? const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: NotifyTheme.coral,
                  )
                : null,
            child: Text(
              opt.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? NotifyTheme.coral : NotifyTheme.textPrimary,
              ),
            ),
          );
        }).toList(),
        builder: (context, controller, child) => InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: NotifyTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: controller.isOpen
                    ? NotifyTheme.coral.withValues(alpha: 0.55)
                    : NotifyTheme.borderDark,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: NotifyTheme.textMuted,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        selectedLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: NotifyTheme.textPrimary,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: controller.isOpen ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: NotifyTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
