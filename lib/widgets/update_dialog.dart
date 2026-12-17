import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../services/update_service.dart';
import '../theme/notify_theme.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _UpdateDialog(info: info),
  );
}

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;

  const _UpdateDialog({required this.info});

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog>
    with WidgetsBindingObserver {
  double? _progress;
  String? _error;
  String? _pendingApkPath;
  bool _awaitingInstallPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _awaitingInstallPermission &&
        _pendingApkPath != null) {
      _resumeInstallAfterPermission();
    }
  }

  Future<void> _resumeInstallAfterPermission() async {
    final canInstall = await NativeBridge.instance.canRequestPackageInstalls();
    if (!mounted) return;
    if (canInstall && _pendingApkPath != null) {
      final path = _pendingApkPath!;
      _awaitingInstallPermission = false;
      _pendingApkPath = null;
      await NativeBridge.instance.installApk(path);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _startUpdate() async {
    setState(() {
      _progress = 0.0;
      _error = null;
    });
    try {
      final path = await UpdateService.instance.downloadApk(
        widget.info,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() => _progress = null);

      final canInstall = await NativeBridge.instance.canRequestPackageInstalls();
      if (!mounted) return;
      if (canInstall) {
        await NativeBridge.instance.installApk(path);
        if (mounted) Navigator.of(context).pop();
      } else {
        _pendingApkPath = path;
        _awaitingInstallPermission = true;
        setState(() {
          _error =
              'Allow "Install unknown apps" for Notify in Settings. Installation will resume automatically when you return.';
        });
        await NativeBridge.instance.requestInstallPermission();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final isDownloading = _progress != null;
    final sizeLabel = _formatSize(widget.info.assetSizeBytes);

    return AlertDialog(
      backgroundColor: NotifyTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: NotifyTheme.borderDark),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: NotifyTheme.coral.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.system_update_rounded,
              color: NotifyTheme.coral,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Update Available',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340, minWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: NotifyTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: NotifyTheme.borderDark),
                  ),
                  child: Text(
                    'v${widget.info.currentVersion} → v${widget.info.latestVersion}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: NotifyTheme.coral,
                    ),
                  ),
                ),
                if (sizeLabel.isNotEmpty)
                  Text(
                    sizeLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: NotifyTheme.textMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: _ReleaseNotesView(markdown: widget.info.releaseNotes),
              ),
            ),
            if (isDownloading) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _progress,
                color: NotifyTheme.coral,
                backgroundColor: NotifyTheme.borderDark,
                borderRadius: BorderRadius.circular(6),
              ),
              const SizedBox(height: 6),
              Text(
                'Downloading ${((_progress ?? 0) * 100).round()}%...',
                style: const TextStyle(
                  fontSize: 12,
                  color: NotifyTheme.textMuted,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFFF8A7A),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (!isDownloading)
          TextButton(
            onPressed: () async {
              await UpdateService.instance.skipVersion(widget.info.latestVersion);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text(
              'Skip',
              style: TextStyle(color: NotifyTheme.textMuted),
            ),
          ),
        TextButton(
          onPressed: isDownloading
              ? null
              : () {
                  final target =
                      widget.info.downloadUrl ?? widget.info.releasePageUrl;
                  NativeBridge.instance.openUrl(target);
                },
          child: const Text('Browser'),
        ),
        FilledButton(
          onPressed: isDownloading || widget.info.downloadUrl == null
              ? null
              : _startUpdate,
          child: Text(isDownloading ? 'Downloading...' : 'Update Now'),
        ),
      ],
    );
  }
}

class _ReleaseNotesView extends StatelessWidget {
  final String markdown;

  const _ReleaseNotesView({required this.markdown});

  @override
  Widget build(BuildContext context) {
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    final inlineRegex = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*|`(.+?)`');

    List<InlineSpan> parseInline(String text, TextStyle baseStyle) {
      final spans = <InlineSpan>[];
      var start = 0;
      for (final match in inlineRegex.allMatches(text)) {
        if (match.start > start) {
          spans.add(TextSpan(text: text.substring(start, match.start)));
        }
        if (match.group(1) != null) {
          spans.add(
            TextSpan(
              text: match.group(1),
              style: baseStyle.copyWith(
                fontWeight: FontWeight.w700,
                color: NotifyTheme.textPrimary,
              ),
            ),
          );
        } else if (match.group(2) != null) {
          spans.add(
            TextSpan(
              text: match.group(2),
              style: baseStyle.copyWith(fontStyle: FontStyle.italic),
            ),
          );
        } else if (match.group(3) != null) {
          spans.add(
            TextSpan(
              text: match.group(3),
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: (baseStyle.fontSize ?? 13) - 0.5,
                color: NotifyTheme.cream,
              ),
            ),
          );
        }
        start = match.end;
      }
      if (start < text.length) {
        spans.add(TextSpan(text: text.substring(start)));
      }
      return spans;
    }

    const bodyStyle = TextStyle(
      fontSize: 13,
      color: NotifyTheme.textMuted,
      height: 1.45,
    );

    var skippingSection = false;
    final bulletTitleRegex = RegExp(r'^\*\*(.+?):?\*\*\s*:?.*$');

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        if (!skippingSection && widgets.isNotEmpty) {
          widgets.add(const SizedBox(height: 6));
        }
        continue;
      }

      if (line.startsWith('#')) {
        final heading = line.replaceFirst(RegExp(r'^#{1,3}\s+'), '').trim();
        final lower = heading.toLowerCase();
        if (lower == 'install' ||
            lower.startsWith('install ') ||
            lower.startsWith('download')) {
          skippingSection = true;
          continue;
        }
        skippingSection = false;
        if (lower.startsWith("what's new")) {
          continue;
        }
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: line.startsWith('### ') ? 13 : 14.5,
                  fontWeight: FontWeight.w700,
                  color: line.startsWith('### ')
                      ? NotifyTheme.coral
                      : NotifyTheme.textPrimary,
                ),
                children: parseInline(heading, bodyStyle),
              ),
            ),
          ),
        );
        continue;
      }

      if (skippingSection) continue;

      if (line.startsWith('- ') || line.startsWith('* ')) {
        var bullet = line.substring(2).trim();
        final titleMatch = bulletTitleRegex.firstMatch(bullet);
        if (titleMatch != null && titleMatch.group(1) != null) {
          bullet = titleMatch.group(1)!.replaceAll(RegExp(r':$'), '').trim();
        }
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1, right: 8),
                  child: Text(
                    '•',
                    style: TextStyle(
                      fontSize: 14,
                      color: NotifyTheme.coral,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: bodyStyle.copyWith(color: NotifyTheme.textPrimary),
                      children: parseInline(bullet, bodyStyle),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text.rich(
              TextSpan(
                style: bodyStyle,
                children: parseInline(line, bodyStyle),
              ),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: widgets,
    );
  }
}
