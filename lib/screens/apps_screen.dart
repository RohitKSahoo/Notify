import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../theme/notify_motion.dart';
import '../theme/notify_theme.dart';
import 'app_config_screen.dart';

class AppsScreen extends StatefulWidget {
  final bool onlyAddedPage;
  final bool inDrawer;

  const AppsScreen({
    super.key,
    this.onlyAddedPage = false,
    this.inDrawer = false,
  });

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

Future<void> showAddedAppsDrawer(
  BuildContext context, {
  VoidCallback? onManageAll,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 320),
      reverseDuration: Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (sheetCtx) {
      final height = MediaQuery.of(sheetCtx).size.height * 0.62;
      return Material(
        color: NotifyTheme.bgDark,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: NotifyTheme.borderDark),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: height,
          child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: NotifyTheme.borderDark,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
              child: Row(
                children: [
                  Text(
                    'Added Apps',
                    style: NotifyTheme.serifHeading.copyWith(
                      color: NotifyTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (onManageAll != null)
                    TextButton(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        onManageAll();
                      },
                      child: const Text('Browse All'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            const Expanded(
              child: AppsScreen(onlyAddedPage: true, inDrawer: true),
            ),
          ],
          ),
        ),
      );
    },
  );
}

class _AppsScreenState extends State<AppsScreen> {
  List<AppConfig> _apps = [];
  String _query = '';
  bool _onlySelected = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final cached = NativeBridge.instance.cachedApplications;
    if (cached != null) {
      _apps = cached;
      _loading = false;
    } else {
      _loadApps();
    }
  }

  Future<void> _loadApps({bool forceRefresh = true}) async {
    if (_apps.isEmpty) {
      setState(() => _loading = true);
    }
    final apps = await NativeBridge.instance
        .getInstalledApplications(forceRefresh: forceRefresh);
    if (mounted) {
      setState(() {
        _apps = apps;
        _loading = false;
      });
    }
  }

  Future<void> _toggleApp(AppConfig app, bool enabled) async {
    final updated = app.copyWith(isEnabled: enabled);
    setState(() {
      final idx = _apps.indexWhere((a) => a.packageName == app.packageName);
      if (idx != -1) _apps[idx] = updated;
    });
    await NativeBridge.instance.updateAppConfig(updated);
  }

  Future<void> _setAllFiltered(List<AppConfig> filtered, bool enabled) async {
    final updatedList =
        filtered.map((a) => a.copyWith(isEnabled: enabled)).toList();
    setState(() {
      final map = {for (final u in updatedList) u.packageName: u};
      _apps = _apps.map((a) => map[a.packageName] ?? a).toList();
    });
    await NativeBridge.instance.bulkUpdateApps(updatedList);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _apps.where((app) {
      if ((widget.onlyAddedPage || _onlySelected) && !app.isEnabled) {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return app.applicationName.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();

    final totalActiveCount = _apps.where((a) => a.isEnabled).length;
    final allFilteredSelected =
        filtered.isNotEmpty && filtered.every((a) => a.isEnabled);

    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search installed apps...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (val) => setState(() => _query = val),
          ),
        ),
        if (!widget.onlyAddedPage)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
            child: Row(
              children: [
                _FilterPill(
                  label: 'All',
                  selected: !_onlySelected,
                  onTap: () => setState(() => _onlySelected = false),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Selected ($totalActiveCount)',
                  selected: _onlySelected,
                  onTap: () => setState(() => _onlySelected = true),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _loading || filtered.isEmpty
                      ? null
                      : () => _setAllFiltered(filtered, !allFilteredSelected),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: allFilteredSelected,
                            activeColor: NotifyTheme.coral,
                            side: const BorderSide(color: NotifyTheme.borderDark),
                            onChanged: _loading || filtered.isEmpty
                                ? null
                                : (val) =>
                                    _setAllFiltered(filtered, val == true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Select All',
                          style: TextStyle(
                            fontSize: 13,
                            color: NotifyTheme.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(
                      child: Text(
                        widget.onlyAddedPage
                            ? 'No apps added yet.'
                            : 'No matching apps.',
                        style: const TextStyle(color: NotifyTheme.textMuted),
                      ),
                    )
                  : RefreshIndicator(
                  onRefresh: () => _loadApps(forceRefresh: true),
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      8,
                      4,
                      8,
                      widget.onlyAddedPage ? 24 : 96,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      indent: 68,
                      endIndent: 16,
                      color: NotifyTheme.borderDark.withValues(alpha: 0.45),
                    ),
                    itemBuilder: (context, index) {
                      final app = filtered[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        leading: app.iconBytes != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.memory(
                                  app.iconBytes!,
                                  width: 38,
                                  height: 38,
                                ),
                              )
                            : const CircleAvatar(
                                radius: 19,
                                child: Icon(Icons.apps, size: 20),
                              ),
                        title: Text(
                          app.applicationName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          '${formatAnnouncementModeLabel(app.announcementMode)}${app.priority ? ' • Priority' : ''}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: NotifyTheme.textMuted,
                          ),
                        ),
                        trailing: _MinimalToggle(
                          value: app.isEnabled,
                          onChanged: (val) => _toggleApp(app, val),
                        ),
                        onTap: () async {
                          final updated =
                              await Navigator.of(context).push<AppConfig>(
                            notifyPageRoute(AppConfigScreen(app: app)),
                          );
                          if (updated != null && mounted) {
                            setState(() {
                              final idx = _apps.indexWhere(
                                  (a) => a.packageName == updated.packageName);
                              if (idx != -1) _apps[idx] = updated;
                            });
                          }
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );

    if (widget.onlyAddedPage && !widget.inDrawer) {
      return Scaffold(
        appBar: AppBar(title: const Text('Added Apps')),
        body: content,
      );
    }
    return content;
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? NotifyTheme.cream : NotifyTheme.surfaceDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? NotifyTheme.cream : NotifyTheme.borderDark,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? NotifyTheme.creamInk : NotifyTheme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MinimalToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _MinimalToggle({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 40,
          height: 22,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            color: value ? NotifyTheme.coral : NotifyTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: value ? NotifyTheme.coral : NotifyTheme.borderDark,
            ),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: value ? Colors.white : NotifyTheme.textMuted,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
