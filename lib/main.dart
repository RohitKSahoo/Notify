import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'screens/apps_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';
import 'services/native_bridge.dart';
import 'services/update_service.dart';
import 'theme/notify_dock_icons.dart';
import 'theme/notify_theme.dart';
import 'widgets/update_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NotifyVoiceApp());
}

class NotifyVoiceApp extends StatelessWidget {
  const NotifyVoiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Notify',
      debugShowCheckedModeBanner: false,
      theme: NotifyTheme.dark(),
      darkTheme: NotifyTheme.dark(),
      themeMode: ThemeMode.dark,
      home: const _RootGate(),
    );
  }
}

class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  bool? _onboardingCompleted;

  @override
  void initState() {
    super.initState();
    _checkOnboarding();
  }

  Future<void> _checkOnboarding() async {
    try {
      final settings = await NativeBridge.instance.getGlobalSettings();
      if (mounted) {
        setState(() => _onboardingCompleted = settings.onboardingCompleted);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _onboardingCompleted = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_onboardingCompleted == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SvgPicture.asset(
                  'assets/icon/Notify.svg',
                  width: 72,
                  height: 72,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Notify',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }

    if (!_onboardingCompleted!) {
      return OnboardingScreen(
        onCompleted: () => setState(() => _onboardingCompleted = true),
      );
    }

    return const HomeShell();
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  bool _dockVisible = true;
  double _scrollAccumulator = 0.0;
  StreamSubscription<Map<dynamic, dynamic>>? _eventSub;

  static const _titles = ['Notify', 'Applications', 'History', 'Settings'];

  @override
  void initState() {
    super.initState();
    _eventSub = NativeBridge.instance.events.listen((event) {
      if (event['type'] == 'open_update_dialog') {
        _openUpdateDialog(force: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdatesOnStart());
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _checkUpdatesOnStart() async {
    final triggered = await NativeBridge.instance.consumeUpdateTrigger();
    await _openUpdateDialog(force: triggered);
  }

  Future<void> _openUpdateDialog({required bool force}) async {
    final info = await UpdateService.instance.checkForUpdates(force: force);
    if (mounted && info.hasUpdate) {
      await showUpdateDialog(context, info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onOpenApps: () => setState(() => _index = 1)),
      const AppsScreen(),
      const HistoryScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: Text.rich(
          TextSpan(
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: NotifyTheme.textPrimary,
              letterSpacing: -0.4,
            ),
            children: [
              TextSpan(text: _titles[_index]),
              const TextSpan(
                text: '.',
                style: TextStyle(color: NotifyTheme.coral),
              ),
            ],
          ),
        ),
      ),
      body: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) {
          if (notification.metrics.axis != Axis.vertical ||
              notification.metrics.outOfRange) {
            return false;
          }
          final delta = notification.scrollDelta ?? 0.0;
          if (delta == 0.0) return false;

          if (notification.metrics.pixels <= 0) {
            _scrollAccumulator = 0.0;
            if (!_dockVisible) setState(() => _dockVisible = true);
            return false;
          }

          if (delta > 0) {
            // Scrolling downwards: accumulate resistance before hiding.
            _scrollAccumulator = _scrollAccumulator < 0 ? delta : _scrollAccumulator + delta;
            if (_scrollAccumulator > 36.0 && _dockVisible) {
              setState(() => _dockVisible = false);
            }
          } else {
            // Scrolling upwards: reappear with bounce.
            _scrollAccumulator = _scrollAccumulator > 0 ? delta : _scrollAccumulator + delta;
            if (_scrollAccumulator < -12.0 && !_dockVisible) {
              setState(() => _dockVisible = true);
            }
          }
          return false;
        },
        child: IndexedStack(
          index: _index,
          children: pages,
        ),
      ),
      bottomNavigationBar: AnimatedSlide(
        offset: _dockVisible ? Offset.zero : const Offset(0, 1.5),
        duration: Duration(milliseconds: _dockVisible ? 460 : 380),
        curve: _dockVisible ? Curves.easeOutBack : Curves.easeInOutCubic,
        child: AnimatedOpacity(
          opacity: _dockVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 280),
          child: _FloatingDock(
            selectedIndex: _index,
            onSelected: (i) {
              HapticFeedback.selectionClick();
              setState(() {
                _index = i;
                _dockVisible = true;
                _scrollAccumulator = 0.0;
              });
            },
          ),
        ),
      ),
    );
  }
}

class _FloatingDock extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _FloatingDock({
    required this.selectedIndex,
    required this.onSelected,
  });

  static const _items = [
    (type: NotifyDockIconType.dashboard, label: 'Dashboard'),
    (type: NotifyDockIconType.apps, label: 'Apps'),
    (type: NotifyDockIconType.history, label: 'History'),
    (type: NotifyDockIconType.settings, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                height: 68,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: NotifyTheme.surfaceDark.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: NotifyTheme.borderDark.withValues(alpha: 0.85),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_items.length, (i) {
                    final item = _items[i];
                    final selected = i == selectedIndex;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: selected
                                ? NotifyTheme.coral.withValues(alpha: 0.16)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: selected ? 1.1 : 1.0,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutBack,
                                child: NotifyDockIcon(
                                  type: item.type,
                                  selected: selected,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? NotifyTheme.cream
                                      : NotifyTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
