import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/notify_theme.dart';

class DropdownOption<T> {
  final T value;
  final String label;

  const DropdownOption({required this.value, required this.label});
}

class NotifyDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<DropdownOption<T>> options;
  final ValueChanged<T> onChanged;

  const NotifyDropdown({
    super.key,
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
        builder: (context, controller, child) => GestureDetector(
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
                          fontWeight: FontWeight.w500,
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

class SegmentedOption<T> {
  final T value;
  final String label;

  const SegmentedOption({required this.value, required this.label});
}

class NotifySegmentedToggle<T> extends StatelessWidget {
  final T value;
  final List<SegmentedOption<T>> options;
  final ValueChanged<T> onChanged;

  const NotifySegmentedToggle({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: NotifyTheme.bgDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NotifyTheme.borderDark),
      ),
      child: Row(
        children: options.map((opt) {
          final selected = opt.value == value;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!selected) {
                  HapticFeedback.selectionClick();
                  onChanged(opt.value);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? NotifyTheme.cream : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    opt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? NotifyTheme.creamInk
                          : NotifyTheme.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
