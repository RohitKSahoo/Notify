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
  static const _categoryOrder = [
    'social',
    'email',
    'finance',
    'shopping',
    'media',
    'productivity',
    'games',
    'other',
  ];

  List<AppConfig> _apps = [];
  String _query = '';
  String _selectedFilter = 'all';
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
      if (widget.onlyAddedPage) {
        if (!app.isEnabled) return false;
      } else if (_selectedFilter == 'selected') {
        if (!app.isEnabled) return false;
      } else if (_selectedFilter != 'all') {
        if (app.appCategory != _selectedFilter) return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return app.applicationName.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();

    final totalActiveCount = _apps.where((a) => a.isEnabled).length;
    final availableCategories = _categoryOrder
        .where((c) => _apps.any((a) => a.appCategory == c))
        .toList();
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
        if (!widget.onlyAddedPage) ...[
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterPill(
                  label: 'All',
                  selected: _selectedFilter == 'all',
                  onTap: () => setState(() => _selectedFilter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Selected ($totalActiveCount)',
                  selected: _selectedFilter == 'selected',
                  onTap: () => setState(() => _selectedFilter = 'selected'),
                ),
                for (final cat in availableCategories) ...[
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: formatAppCategoryLabel(cat),
                    selected: _selectedFilter == cat,
                    onTap: () => setState(() => _selectedFilter = cat),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
            child: Row(
              children: [
                Text(
                  '${filtered.length} apps',
                  style: const TextStyle(
                    fontSize: 12,
                    color: NotifyTheme.textMuted,
                  ),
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
        ],
        Expanded(
          child: _loading
              ? _AppsSkeletonList(onlyAddedPage: widget.onlyAddedPage)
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
                          '${formatAnnouncementModeLabel(app.announcementMode)}'
                          '${app.triggerMode != 'inherit' ? ' • ${formatTriggerModeLabel(app.triggerMode)}' : ''}'
                          '${app.priority ? ' • Priority' : ''}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: NotifyTheme.textMuted,
                          ),
                        ),
                        trailing: Switch(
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

class _AppsSkeletonList extends StatefulWidget {
  final bool onlyAddedPage;

  const _AppsSkeletonList({required this.onlyAddedPage});

  @override
  State<_AppsSkeletonList> createState() => _AppsSkeletonListState();
}

class _AppsSkeletonListState extends State<_AppsSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.78).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
      ),
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          8,
          4,
          8,
          widget.onlyAddedPage ? 24 : 96,
        ),
        itemCount: 10,
        separatorBuilder: (context, index) => Divider(
          height: 1,
          indent: 68,
          endIndent: 16,
          color: NotifyTheme.borderDark.withValues(alpha: 0.45),
        ),
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: NotifyTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: index.isEven ? 140 : 110,
                      height: 14,
                      decoration: BoxDecoration(
                        color: NotifyTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 64,
                      height: 10,
                      decoration: BoxDecoration(
                        color: NotifyTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 44,
                height: 26,
                decoration: BoxDecoration(
                  color: NotifyTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
