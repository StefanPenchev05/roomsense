import 'package:roomsense/shared/presentation/strings.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Shared single-choice and checkable menu. An empty set means all items.
class ChoiceButton<T extends Object> extends StatelessWidget {
  const ChoiceButton({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.choices,
    this.all,
    this.selected,
    this.multiple,
    this.onChange,
    this.onSelect,
  });
  final String label;
  final String hint;
  final IconData icon;
  final Map<T, String> choices;
  final String? all;
  final T? selected;
  final Set<T>? multiple;
  final ValueChanged<Set<T>>? onChange;
  final ValueChanged<T?>? onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final checked = multiple;
    final active =
        all != null && (selected != null || checked?.isNotEmpty == true);
    Widget option(T? key, String name) {
      final marked = checked == null
          ? key == selected
          : key == null
          ? checked.isEmpty
          : checked.contains(key);
      return MenuItemButton(
        closeOnActivate: checked == null || key == null,
        leadingIcon: SizedBox.square(
          dimension: 18,
          child: marked
              ? Icon(LucideIcons.check, size: 16, color: colors.primary)
              : null,
        ),
        onPressed: () {
          if (checked == null) {
            onSelect!(key);
            return;
          }
          final next = {...checked};
          if (key == null) {
            next.clear();
          } else if (!next.remove(key)) {
            next.add(key);
          }
          onChange!(
            next.length == choices.length && choices.length > 1 ? {} : next,
          );
        },
        child: Semantics(
          selected: marked,
          child: Text(name, style: theme.textTheme.bodyMedium),
        ),
      );
    }

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: const WidgetStatePropertyAll(Color(0x30243867)),
        side: WidgetStatePropertyAll(BorderSide(color: colors.outlineVariant)),
        maximumSize: const WidgetStatePropertyAll(Size(400, 430)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      menuChildren: [
        if (all != null) option(null, all!),
        for (final e in choices.entries) option(e.key, e.value),
        if (checked != null)
          MenuItemButton(
            onPressed: () {},
            leadingIcon: const SizedBox(width: 18),
            child: Text(
              context.tr('Done'),
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.primary,
              ),
            ),
          ),
      ],
      builder: (context, controller, child) => Tooltip(
        message: hint,
        child: OutlinedButton(
          onPressed: choices.isEmpty
              ? null
              : controller.isOpen
              ? controller.close
              : controller.open,
          style: OutlinedButton.styleFrom(
            foregroundColor: active ? colors.primary : colors.onSurface,
            backgroundColor: active
                ? Color.alphaBlend(
                    colors.primary.withValues(alpha: .065),
                    colors.surface,
                  )
                : colors.surface,
            side: BorderSide(
              color: active
                  ? colors.primary.withValues(alpha: .36)
                  : colors.outlineVariant,
            ),
            minimumSize: const Size(36, 36),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            textStyle: theme.textTheme.titleSmall?.copyWith(fontSize: 13),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: active ? colors.primary : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Flexible(child: Text(label)),
              const SizedBox(width: 9),
              Icon(LucideIcons.chevronDown, size: 14, color: colors.outline),
            ],
          ),
        ),
      ),
    );
  }
}
