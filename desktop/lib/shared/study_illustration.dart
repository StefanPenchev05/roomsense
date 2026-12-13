import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Decorative only. The sensor symbols don't represent live readings.
class StudyIllustration extends StatelessWidget {
  const StudyIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: FittedBox(
          child: SizedBox(
            width: 600,
            height: 300,
            child: CustomPaint(
              painter: _Backdrop(colors.brightness),
              child: Stack(
                children: [
                  Positioned(
                    top: 9,
                    left: 165,
                    width: 270,
                    height: 270,
                    child: Image.asset(
                      'assets/images/study.png',
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const Positioned(
                    top: 67,
                    left: 89,
                    child: _SensorIcon(
                      LucideIcons.thermometer,
                      Color(0xFFFF8056),
                    ),
                  ),
                  const Positioned(
                    top: 198,
                    left: 116,
                    child: _SensorIcon(LucideIcons.wind, Color(0xFF0FB599)),
                  ),
                  const Positioned(
                    top: 115,
                    right: 84,
                    child: _SensorIcon(LucideIcons.droplet, Color(0xFF3475FF)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SensorIcon extends StatelessWidget {
  const _SensorIcon(this.icon, this.color);
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .10),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
          const BoxShadow(
            color: Color(0x0C273E77),
            offset: Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Icon(icon, size: 24, color: color),
    );
  }
}

class _Backdrop extends CustomPainter {
  const _Backdrop(this.brightness);
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = brightness == Brightness.dark;
    final ink = Paint();
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(1, .52);
    final radius = size.width / 2;
    ink.shader = RadialGradient(
      colors: [
        dark ? const Color(0x34334FA4) : const Color(0xFFE5EFFF),
        dark ? const Color(0x00334FA4) : const Color(0x00E5EFFF),
      ],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    canvas.drawCircle(Offset.zero, radius, ink);
    canvas.restore();

    ink.shader = null;
    for (var x = -288; x <= 288; x += 16) {
      for (var y = -144; y <= 144; y += 16) {
        final distance = Offset(x / 300, y / 155).distance;
        if (distance >= 1) continue;
        ink.color = const Color(0xFF779BDF)
            .withValues(alpha: (1 - distance) * .68);
        canvas.drawCircle(Offset(300.0 + x, 150.0 + y), 1.05, ink);
      }
    }

    ink
      ..color = dark ? const Color(0x66000000) : const Color(0x3324489C)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13);
    canvas.drawOval(const Rect.fromLTWH(199, 222, 202, 44), ink);

    ink
      ..maskFilter = null
      ..color = dark ? const Color(0xFF5575AB) : const Color(0xFFA8BFF3)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final (start, end, y) in [
      (137, 182, 91.0),
      (164, 182, 222.0),
      (422, 468, 139.0),
    ]) {
      for (var x = start; x < end; x += 7) {
        canvas.drawLine(Offset(x.toDouble(), y), Offset(x + 3.0, y), ink);
      }
    }
  }

  @override
  bool shouldRepaint(_Backdrop oldDelegate) =>
      oldDelegate.brightness != brightness;
}
