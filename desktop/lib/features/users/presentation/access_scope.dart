import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/access.dart';
import '../domain/authentication.dart';
export '../domain/access.dart';

class AccessScope extends InheritedWidget {
  const AccessScope({super.key, required this.grant, required super.child});
  final AuthSession? grant;
  static AuthSession? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccessScope>()?.grant;
  @override
  bool updateShouldNotify(AccessScope oldWidget) => oldWidget.grant != grant;
}

extension AccessContext on BuildContext {
  bool can(Permission right) => AccessScope.of(this)?.allows(right) ?? false;
}

class AccessDenied extends StatelessWidget {
  const AccessDenied({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.lockKeyhole,
            size: 34,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('Access denied'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Your role does not include this section. Contact an administrator.',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
