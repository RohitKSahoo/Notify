import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';
import '../theme/notify_motion.dart';
import '../theme/notify_theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<AnnouncementRecord> _items = [];
  bool _loading = true;
  StreamSubscription<Map<dynamic, dynamic>>? _sub;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _sub = NativeBridge.instance.events.listen((event) {
      if (event['type'] == 'history_added') {
        _loadHistory();
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final items = await NativeBridge.instance.getAnnouncementHistory(limit: 100);
    if (mounted) {
      setState(() {
        _items = items;
        _loading = false;
      });
    }
  }

  Future<void> _clearHistory() async {
    await NativeBridge.instance.clearAnnouncementHistory();
    _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Text(
                '${_items.length} local entries',
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _items.isEmpty ? null : _clearHistory,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear History'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _items.isEmpty
              ? const Center(
                  child: Text('No announcement history recorded.'),
                )
              : RefreshIndicator(
                  onRefresh: _loadHistory,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 96),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final rec = _items[index];
                      return StaggeredEntrance(
                        index: index,
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              rec.status == 'spoken'
                                  ? Icons.check_circle_outline
                                  : rec.status == 'failed'
                                      ? Icons.error_outline
                                      : Icons.filter_alt_outlined,
                              color: rec.status == 'spoken'
                                  ? NotifyTheme.coral
                                  : rec.status == 'failed'
                                      ? theme.colorScheme.error
                                      : NotifyTheme.textMuted,
                            ),
                            title: Text(
                              rec.applicationName,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${formatAnnouncementModeLabel(rec.announcementMode)} • ${rec.status}${rec.errorCode.isNotEmpty ? ' (${rec.errorCode})' : ''}',
                                ),
                                if (rec.spokenText != null &&
                                    rec.spokenText!.isNotEmpty)
                                  Text(
                                    rec.spokenText!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            ),
                            trailing: Text(
                              _formatTimestamp(rec.timestamp),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  String _formatTimestamp(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.month}/${dt.day} $h:$m $period';
  }
}
