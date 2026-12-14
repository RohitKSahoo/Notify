import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../theme/notify_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  GlobalSettings _settings = const GlobalSettings();
  SystemStatus _status = SystemStatus.empty();
  List<ScheduleRule> _schedules = [];
  List<String> _languages = ['en-US'];
  bool _loading = true;
  int _expandedIndex = -1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      NativeBridge.instance.getGlobalSettings(),
      NativeBridge.instance.getSystemStatus(),
      NativeBridge.instance.getSchedules(),
      NativeBridge.instance.getAvailableLanguages(),
    ]);
    if (!mounted) return;
    setState(() {
      _settings = results[0] as GlobalSettings;
      _status = results[1] as SystemStatus;
      _schedules = (results[2] as List<ScheduleRule>)
          .where((s) => s.packageName.isEmpty)
          .toList();
      _languages = results[3] as List<String>;
      if (!_languages.contains(_settings.speechLanguage)) {
        _languages = [_settings.speechLanguage, ..._languages];
      }
      _loading = false;
    });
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
      ],
    );
  }

  Widget _buildAnnouncementSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _settings.defaultAnnouncementMode,
          decoration: const InputDecoration(
            labelText: 'Default Announcement Mode',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'app_only', child: Text('App Name Only')),
            DropdownMenuItem(value: 'app_title', child: Text('App + Title')),
            DropdownMenuItem(value: 'full', child: Text('Full Content')),
          ],
          onChanged: (val) {
            if (val != null) {
              _update(_settings.copyWith(defaultAnnouncementMode: val));
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _settings.speechLanguage,
          decoration: const InputDecoration(
            labelText: 'Speech Language',
            border: OutlineInputBorder(),
          ),
          items: _languages
              .map((l) => DropdownMenuItem(value: l, child: Text(l)))
              .toList(),
          onChanged: (val) {
            if (val != null) {
              _update(_settings.copyWith(speechLanguage: val));
            }
          },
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
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _settings.bluetoothPreference,
          decoration: const InputDecoration(
            labelText: 'Audio Output Preference',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(
              value: 'any',
              child: Text(
                'Any Available Output (Speaker / Headphones)',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'prefer_bluetooth',
              child: Text(
                'Prefer Connected Bluetooth',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'private_only',
              child: Text(
                'Only When Headphones / Bluetooth Connected',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: (val) {
            if (val != null) {
              _update(_settings.copyWith(bluetoothPreference: val));
            }
          },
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
          title: const Text('Announce Incoming Calls'),
          subtitle: Text(
            _status.callScreeningRoleGranted
                ? 'Cellular & VoIP calls announced once; stops on answer or decline.'
                : 'VoIP calls active. Grant Call Screening & Phone permissions for cellular calls.',
          ),
          value: _settings.announceCalls,
          onChanged: (val) async {
            await _update(_settings.copyWith(announceCalls: val));
            if (val &&
                (!_status.callScreeningRoleGranted ||
                    !_status.readPhoneStateGranted)) {
              await NativeBridge.instance.requestCallPermissions();
              _load();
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
                        'When off, announces "Incoming call" without speaking the caller name.',
                      ),
                      value: _settings.announceCallerName,
                      onChanged: (val) =>
                          _update(_settings.copyWith(announceCallerName: val)),
                    ),
                    if (!_status.callScreeningRoleGranted ||
                        !_status.readPhoneStateGranted)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () async {
                            await NativeBridge.instance
                                .requestCallPermissions();
                            _load();
                          },
                          icon: const Icon(Icons.phone_in_talk_outlined),
                          label: const Text('Grant Cellular Call Permissions'),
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
}
