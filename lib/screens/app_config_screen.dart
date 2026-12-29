import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../theme/notify_theme.dart';
import '../widgets/notify_controls.dart';

class AppConfigScreen extends StatefulWidget {
  final AppConfig app;

  const AppConfigScreen({super.key, required this.app});

  @override
  State<AppConfigScreen> createState() => _AppConfigScreenState();
}

class _AppConfigScreenState extends State<AppConfigScreen> {
  late AppConfig _config;
  late TextEditingController _excludedCtrl;
  List<ScheduleRule> _appSchedules = [];

  static const _modes = [
    'default',
    'app_only',
    'app_title',
    'full',
    'disabled',
  ];

  static const _triggerModes = [
    'inherit',
    'headphones_only',
    'locked_only',
    'always',
  ];

  String _triggerHint(String mode) {
    switch (mode) {
      case 'headphones_only':
        return 'Announces only when wired, Bluetooth, or external audio is connected.';
      case 'locked_only':
        return 'Announces only when the phone is locked, bypassing Silent & DND.';
      case 'always':
        return 'Always announces regardless of lock state, Silent, DND, or audio output.';
      default:
        return 'Follows the global Trigger Mode in Settings.';
    }
  }

  @override
  void initState() {
    super.initState();
    _config = widget.app;
    _excludedCtrl = TextEditingController(text: _config.excludedCategories);
    _loadSchedules();
  }

  @override
  void dispose() {
    _excludedCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSchedules() async {
    final all = await NativeBridge.instance.getSchedules();
    if (mounted) {
      setState(() {
        _appSchedules =
            all.where((s) => s.packageName == _config.packageName).toList();
      });
    }
  }

  Future<void> _addAppSchedule() async {
    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: '${_config.applicationName} Start Time',
    );
    if (start == null || !mounted) return;
    final end = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
      helpText: '${_config.applicationName} End Time',
    );
    if (end == null || !mounted) return;

    await NativeBridge.instance.saveSchedule(
      ScheduleRule(
        id: 0,
        name: '${_config.applicationName} Window',
        startMinutes: start.hour * 60 + start.minute,
        endMinutes: end.hour * 60 + end.minute,
        daysOfWeek: '1,2,3,4,5,6,7',
        isEnabled: true,
        packageName: _config.packageName,
      ),
    );
    _loadSchedules();
  }

  Future<void> _saveAndClose() async {
    final finalConfig = _config.copyWith(
      excludedCategories: _excludedCtrl.text.trim(),
    );
    await NativeBridge.instance.updateAppConfig(finalConfig);
    if (mounted) {
      Navigator.of(context).pop(finalConfig);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_config.applicationName),
        actions: [
          TextButton(
            onPressed: _saveAndClose,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Enable Announcements'),
            subtitle: Text(_config.packageName),
            value: _config.isEnabled,
            onChanged: (val) =>
                setState(() => _config = _config.copyWith(isEnabled: val)),
          ),
          const Divider(),
          const SizedBox(height: 8),
          NotifyDropdown<String>(
            label: 'Announcement Mode',
            value: _modes.contains(_config.announcementMode)
                ? _config.announcementMode
                : 'default',
            options: _modes
                .map(
                  (m) => DropdownOption(
                    value: m,
                    label: formatAnnouncementModeLabel(m),
                  ),
                )
                .toList(),
            onChanged: (val) =>
                setState(() => _config = _config.copyWith(announcementMode: val)),
          ),
          const SizedBox(height: 16),
          Text('Trigger Condition', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          NotifySegmentedToggle<String>(
            value: _triggerModes.contains(_config.triggerMode)
                ? _config.triggerMode
                : 'inherit',
            options: const [
              SegmentedOption(value: 'inherit', label: 'Global'),
              SegmentedOption(value: 'headphones_only', label: 'Audio / BT'),
              SegmentedOption(value: 'locked_only', label: 'Locked'),
              SegmentedOption(value: 'always', label: 'Always'),
            ],
            onChanged: (val) =>
                setState(() => _config = _config.copyWith(triggerMode: val)),
          ),
          const SizedBox(height: 8),
          Text(
            _triggerHint(_config.triggerMode),
            style: theme.textTheme.bodySmall?.copyWith(
              color: NotifyTheme.textMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('Priority Application'),
            subtitle: const Text(
                'Places announcements ahead of non-priority items in queue.'),
            value: _config.priority,
            onChanged: (val) =>
                setState(() => _config = _config.copyWith(priority: val)),
          ),
          const SizedBox(height: 12),
          Text(
            _config.maxLength == 0
                ? 'Maximum Length: Inherit Global'
                : 'Maximum Length: ${_config.maxLength} chars',
            style: theme.textTheme.titleSmall,
          ),
          Slider(
            min: 0,
            max: 400,
            divisions: 8,
            value: _config.maxLength.toDouble(),
            label: _config.maxLength == 0 ? 'Global' : '${_config.maxLength}',
            onChanged: (val) => setState(
              () => _config = _config.copyWith(maxLength: val.round()),
            ),
          ),
          Text(
            _config.speechRate == 0.0
                ? 'Speech Speed: Inherit Global'
                : 'Speech Speed: ${_config.speechRate.toStringAsFixed(1)}x',
            style: theme.textTheme.titleSmall,
          ),
          Slider(
            min: 0.0,
            max: 2.0,
            divisions: 20,
            value: _config.speechRate.clamp(0.0, 2.0),
            onChanged: (val) => setState(
              () => _config = _config.copyWith(speechRate: val < 0.5 ? 0.0 : val),
            ),
          ),
          Text(
            _config.speechPitch == 0.0
                ? 'Speech Pitch: Inherit Global'
                : 'Speech Pitch: ${_config.speechPitch.toStringAsFixed(1)}',
            style: theme.textTheme.titleSmall,
          ),
          Slider(
            min: 0.0,
            max: 2.0,
            divisions: 20,
            value: _config.speechPitch.clamp(0.0, 2.0),
            onChanged: (val) => setState(
              () => _config =
                  _config.copyWith(speechPitch: val < 0.5 ? 0.0 : val),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _excludedCtrl,
            decoration: const InputDecoration(
              labelText: 'Excluded Notification Categories (comma-separated)',
              hintText: 'e.g. promo, recommendation, social',
              border: OutlineInputBorder(),
            ),
          ),
          const Divider(height: 28),
          Row(
            children: [
              Text('App Schedule Override', style: theme.textTheme.titleSmall),
              const Spacer(),
              TextButton.icon(
                onPressed: _addAppSchedule,
                icon: const Icon(Icons.add),
                label: const Text('Add Window'),
              ),
            ],
          ),
          if (_appSchedules.isEmpty)
            Text(
              'Uses global schedules.',
              style: theme.textTheme.bodySmall,
            )
          else
            ..._appSchedules.map(
              (s) => Card(
                child: ListTile(
                  title: Text(
                    '${formatMinutesOfDay(s.startMinutes)} – ${formatMinutesOfDay(s.endMinutes)}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await NativeBridge.instance.deleteSchedule(s.id);
                      _loadSchedules();
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
