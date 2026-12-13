import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../profile_controller.dart';
import '../profile_summary.dart';
import 'profile_editor.dart';

class ProfileBanner extends StatelessWidget {
  const ProfileBanner(this.account, this.info, {super.key});
  final Account account;
  final PersonalInfo info;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final condition = account.active ? Condition.healthy : Condition.unknown;
    return Panel(
      padding: EdgeInsets.zero,
      child: CustomPaint(
        painter: _Signal(colors.primary),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final narrow = bounds.maxWidth < 630 * scale;
              final avatar = ProfileAvatar(info, radius: narrow ? 32 : 44);
              final identity = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Text(
                        displayName(context, info),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 24,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: condition.color.withValues(alpha: .11),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Dot(condition, size: 7),
                            const SizedBox(width: 6),
                            Text(
                              context.tr(
                                account.active ? 'Active' : 'Inactive',
                              ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: condition.ink(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text('@${info.username}', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      for (final item in [
                        (
                          LucideIcons.shieldCheck,
                          context.tr(account.owner.role),
                        ),
                        (LucideIcons.building2, account.workspace),
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(item.$1, color: colors.outline, size: 15),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                item.$2,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (info.bio.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(info.bio, style: theme.textTheme.bodyMedium),
                  ],
                ],
              );
              final edit = FilledButton.icon(
                onPressed: () => editProfile(context),
                icon: const Icon(LucideIcons.pencil, size: 16),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                ),
                label: Text(context.tr('Edit profile')),
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 18,
                      runSpacing: 8,
                      children: [avatar, edit],
                    ),
                    const SizedBox(height: 14),
                    identity,
                  ],
                );
              }
              return Row(
                children: [
                  avatar,
                  const SizedBox(width: 22),
                  Expanded(child: identity),
                  const SizedBox(width: 24),
                  edit,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Signal extends CustomPainter {
  const _Signal(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          colors: [color.withValues(alpha: 0), color.withValues(alpha: .09)],
          stops: const [.45, 1],
        ).createShader(area),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0), color.withValues(alpha: .15)],
      ).createShader(area);
    for (var i = 0; i < 14; i++) {
      final line = Path();
      for (double x = 0; x <= 1.01; x += .01) {
        final dx = size.width * (.48 + x * .52);
        final dy =
            size.height *
            (.66 + i * .028 + .22 * math.sin(9 * x + i * .12) - .4 * x);
        if (x == 0) {
          line.moveTo(dx, dy);
        } else {
          line.lineTo(dx, dy);
        }
      }
      canvas.drawPath(line, pen);
    }
  }

  @override
  bool shouldRepaint(_Signal old) => color != old.color;
}
