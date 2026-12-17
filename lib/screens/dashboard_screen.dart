import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../theme/notify_motion.dart';
import '../theme/notify_theme.dart';
import 'apps_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenApps;

  const DashboardScreen({super.key, required this.onOpenApps});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  SystemStatus _status = SystemStatus.empty();
  GlobalSettings _settings = const GlobalSettings();
  List<AnnouncementRecord> _recent = [];
  Map<String, Uint8List> _appIcons = {};
  StreamSubscription<Map<dynamic, dynamic>>? _sub;
  bool _loading = true;
  static bool _hasPlayedThisLaunch = false;

  late final AnimationController _introCtrl;
  late final Animation<Offset> _cardSlide;
  late final Animation<double> _cardFade;
  late final Animation<double> _orbBloom;
  late final Animation<Offset> _stripSlide;
  late final Animation<double> _stripFade;
  late final Animation<Offset> _summarySlide;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
    if (_hasPlayedThisLaunch) {
      _introCtrl.value = 1.0;
    }
    _cardSlide = Tween<Offset>(
      begin: const Offset(0, 0.85),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutCubic),
    ));
    _cardFade = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.0, 0.16, curve: Curves.easeOut),
    );
    _orbBloom = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.28, 0.68, curve: Curves.easeOutCubic),
    );
    _stripSlide = Tween<Offset>(
      begin: const Offset(0, -1.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.42, 0.72, curve: Curves.easeOutCubic),
    ));
    _stripFade = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.42, 0.62, curve: Curves.easeOut),
    );
    _summarySlide = Tween<Offset>(
      begin: const Offset(0, 1.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.45, 0.92, curve: Curves.easeOutCubic),
    ));

    _loadAll();
    _sub = NativeBridge.instance.events.listen((_) => _loadAll());
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _sub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    final results = await Future.wait([
      NativeBridge.instance.getSystemStatus(),
      NativeBridge.instance.getGlobalSettings(),
      NativeBridge.instance.getAnnouncementHistory(limit: 5),
    ]);
    if (!mounted) return;
    setState(() {
      _status = results[0] as SystemStatus;
      _settings = results[1] as GlobalSettings;
      _recent = results[2] as List<AnnouncementRecord>;
      _loading = false;
    });

    if (_recent.isNotEmpty && _appIcons.isEmpty) {
      _loadIconsInBackground();
    }

    if (!_hasPlayedThisLaunch) {
      _hasPlayedThisLaunch = true;
      _introCtrl.forward(from: 0.0);
    }
  }

  Future<void> _loadIconsInBackground() async {
    final apps = await NativeBridge.instance.getInstalledApplications();
    if (!mounted) return;
    setState(() {
      _appIcons = {
        for (final a in apps)
          if (a.iconBytes != null) a.packageName: a.iconBytes!,
      };
    });
  }

  Future<void> _updateSettings(GlobalSettings updated) async {
    setState(() => _settings = updated);
    await NativeBridge.instance.updateGlobalSettings(updated);
  }

  IconData _ringerIcon() {
    switch (_status.ringerMode) {
      case 'silent':
        return Icons.volume_off_rounded;
      case 'vibrate':
        return Icons.vibration_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  IconData _audioIcon() {
    switch (_status.audioRoute) {
      case 'bluetooth':
        return Icons.bluetooth_audio_rounded;
      case 'wired':
        return Icons.headphones_rounded;
      default:
        return Icons.speaker_phone_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final detected = _status.diagnostics['detected'] ?? 0;
    final spoken = _status.diagnostics['spoken'] ?? 0;
    final filtered = _status.diagnostics['filtered'] ?? 0;
    final errors = (_status.diagnostics['ttsErrors'] ?? 0) +
        (_status.diagnostics['audioFocusFailures'] ?? 0);
    final ratio = detected > 0 ? spoken / detected : 0.0;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 26),
              child: Column(
                children: [
                  if (!_status.notificationListenerEnabled)
                    StaggeredEntrance(
                      index: 0,
                      child: Card(
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 20,
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Notification Access Required',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            theme.colorScheme.onErrorContainer,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Enable Notify in Notification Access settings to detect notifications.',
                                      style: TextStyle(
                                        color:
                                            theme.colorScheme.onErrorContainer,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  FilledButton.tonal(
                                    onPressed: () => NativeBridge.instance
                                        .openNotificationListenerSettings(),
                                    child: const Text('Grant'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (!_status.ttsReady)
                    StaggeredEntrance(
                      index: 0,
                      child: Card(
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.record_voice_over_outlined,
                                    size: 20,
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Text-to-Speech Unavailable',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            theme.colorScheme.onErrorContainer,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Check Android Text-to-Speech engine settings or installed voice data.',
                                style: TextStyle(
                                  color: theme.colorScheme.onErrorContainer,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_status.mediaVolumePercent == 0 &&
                      !_settings.autoVolumeWhenMuted)
                    StaggeredEntrance(
                      index: 0,
                      child: Card(
                        color: theme.colorScheme.tertiaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.volume_off_rounded,
                                    size: 20,
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Media Volume is 0%',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: theme
                                            .colorScheme.onTertiaryContainer,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Enable auto-volume to temporarily raise volume during announcements.',
                                      style: TextStyle(
                                        color: theme
                                            .colorScheme.onTertiaryContainer,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  FilledButton.tonal(
                                    onPressed: () => _updateSettings(
                                      _settings.copyWith(
                                          autoVolumeWhenMuted: true),
                                    ),
                                    child: const Text('Enable'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  FadeTransition(
                    opacity: _cardFade,
                    child: SlideTransition(
                      position: _cardSlide,
                      child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Announcements Enabled',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                _settings.masterEnabled
                                    ? (_settings.isPaused
                                        ? 'Temporarily paused'
                                        : 'Monitoring selected apps in background')
                                    : 'Announcement output disabled',
                              ),
                              value: _settings.masterEnabled,
                              onChanged: (val) => _updateSettings(
                                _settings.copyWith(
                                  masterEnabled: val,
                                  isPaused: false,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _orbBloom,
                                builder: (context, _) => VoiceWaveformOrb(
                                  isActive: _settings.masterEnabled,
                                  isPaused: _settings.isPaused,
                                  isSpeaking: _status.isSpeaking,
                                  primaryCount: spoken,
                                  primaryLabel: 'spoken',
                                  ratio: ratio,
                                  bloomProgress: _orbBloom.value,
                                ),
                              ),
                            ),
                            if (_settings.masterEnabled) ...[
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: (_status.isSpeaking ||
                                        _status.queueSize > 0)
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextButton.icon(
                                                onPressed: () => NativeBridge
                                                    .instance
                                                    .stopAnnouncement(),
                                                icon: const Icon(Icons
                                                    .stop_circle_outlined),
                                                label:
                                                    const Text('Stop Current'),
                                              ),
                                            ),
                                            Expanded(
                                              child: TextButton.icon(
                                                onPressed: () => NativeBridge
                                                    .instance
                                                    .clearQueue(),
                                                icon: const Icon(
                                                    Icons.clear_all_rounded),
                                                label: Text(
                                                    'Clear Queue (${_status.queueSize})'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                  const SizedBox(height: 18),
                  ClipRect(
                    child: FadeTransition(
                      opacity: _stripFade,
                      child: SlideTransition(
                        position: _stripSlide,
                        child: Row(
                      children: [
                        Expanded(
                          child: _InlineStatusItem(
                            icon: Icons.notifications_active_outlined,
                            label: '${_status.enabledAppCount} Apps',
                            onTap: () async {
                              await showAddedAppsDrawer(
                                context,
                                onManageAll: widget.onOpenApps,
                              );
                              _loadAll();
                            },
                          ),
                        ),
                        const _StatusDivider(),
                        Expanded(
                          child: _InlineStatusItem(
                            icon: _ringerIcon(),
                            label: 'Ringer',
                          ),
                        ),
                        const _StatusDivider(),
                        Expanded(
                          child: _InlineStatusItem(
                            icon: _status.dndMode == 'off'
                                ? Icons.do_not_disturb_off_outlined
                                : Icons.do_not_disturb_on_outlined,
                            label: 'DND',
                          ),
                        ),
                        const _StatusDivider(),
                        Expanded(
                          child: _InlineStatusItem(
                            icon: _audioIcon(),
                            label: 'Audio',
                          ),
                        ),
                      ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final remaining = (constraints.viewportMainAxisExtent -
                      constraints.precedingScrollExtent)
                  .clamp(0.0, double.infinity);
              return SliverToBoxAdapter(
                child: SlideTransition(
                  position: _summarySlide,
                  child: Container(
                    constraints: BoxConstraints(minHeight: remaining),
                    decoration: const BoxDecoration(
                color: NotifyTheme.cream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activity Summary',
                    style: NotifyTheme.serifHeading.copyWith(
                      color: NotifyTheme.creamInk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _DiagStat('Detected', detected),
                      _DiagStat('Spoken', spoken, highlight: true),
                      _DiagStat('Filtered', filtered),
                      _DiagStat('Errors', errors),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Recent Activity',
                    style: NotifyTheme.serifHeading.copyWith(
                      color: NotifyTheme.creamInk,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_recent.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: NotifyTheme.creamInk.withValues(alpha: 0.1),
                        ),
                      ),
                      child: const Text(
                        'No announcements recorded yet.',
                        style: TextStyle(color: NotifyTheme.creamMuted),
                      ),
                    )
                  else
                    ..._recent.asMap().entries.map((entry) {
                      final rec = entry.value;
                      final iconBytes = _appIcons[rec.packageName];
                      return StaggeredEntrance(
                        index: entry.key + 3,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  NotifyTheme.creamInk.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              leading: iconBytes != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.memory(
                                        iconBytes,
                                        width: 38,
                                        height: 38,
                                      ),
                                    )
                                  : Icon(
                                      rec.status == 'spoken'
                                          ? Icons.check_circle_outline
                                          : rec.status == 'failed'
                                              ? Icons.error_outline
                                              : Icons.filter_alt_outlined,
                                      color: rec.status == 'spoken'
                                          ? NotifyTheme.coral
                                          : rec.status == 'failed'
                                              ? Colors.redAccent
                                              : NotifyTheme.creamMuted,
                                    ),
                              title: Text(
                                rec.applicationName,
                                style: const TextStyle(
                                  color: NotifyTheme.creamInk,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${formatAnnouncementModeLabel(rec.announcementMode)} • ${rec.status}${rec.errorCode.isNotEmpty ? ' (${rec.errorCode})' : ''}',
                                style: const TextStyle(
                                  color: NotifyTheme.creamMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: Text(
                                _formatTime(rec.timestamp),
                                style: const TextStyle(
                                  color: NotifyTheme.creamMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
            ),
          );
            },
          ),
        ],
      ),
    );
  }

  String _formatTime(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $period';
  }
}

class _InlineStatusItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _InlineStatusItem({
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 19, color: NotifyTheme.coral),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: onTap != null
                ? NotifyTheme.textPrimary
                : NotifyTheme.textMuted,
            fontWeight: onTap != null ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: content,
      ),
    );
  }
}

class _StatusDivider extends StatelessWidget {
  const _StatusDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      color: NotifyTheme.borderDark,
    );
  }
}

class _DiagStat extends StatelessWidget {
  final String label;
  final int value;
  final bool highlight;

  const _DiagStat(this.label, this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedCount(
          value: value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: highlight ? NotifyTheme.coral : NotifyTheme.creamInk,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: NotifyTheme.creamMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
