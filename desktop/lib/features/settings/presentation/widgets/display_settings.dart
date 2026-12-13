import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../settings_scope.dart';
import 'setting_controls.dart';

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupCard('Appearance', [
          LayoutBuilder(
            builder: (context, bounds) {
              final width = (bounds.maxWidth - 24) / 3;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in ['light', 'dark', 'system'])
                    SizedBox(
                      width: width < 95 ? bounds.maxWidth : width,
                      child: _Preview(item),
                    ),
                ],
              );
            },
          ),
        ], description: 'Choose a theme or follow your computer’s appearance.'),
        gap,
        GroupCard('Accessibility', [
          const Pick(
            'Text size',
            Pref.size,
            {90: 'Small', 100: 'Default', 115: 'Large', 130: 'Extra large'},
            icon: LucideIcons.type,
            note: 'Adjust text throughout RoomSense.',
          ),
          const Toggle(
            'Reduce motion',
            Pref.reduceMotion,
            note: 'Minimise animated transitions. System motion preferences are always respected.',
          ),
          SettingRow(
            'Text preview',
            Text(
              '${context.tr("Temperature")}  ${context.display.format(Metric.temperature, 22.4)}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ]),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.mode);
  final String mode;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = context.prefs.get(Pref.theme) == mode;
    final title = context.tr(switch (mode) {
      'light' => 'Light',
      'dark' => 'Dark',
      _ => 'Automatic',
    });
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: ValueKey('theme-$mode'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.settings.set(Pref.theme, mode),
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  width: 2,
                  color: selected ? colors.primary : Colors.transparent,
                ),
              ),
              padding: const EdgeInsets.all(3),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 104,
                  width: double.infinity,
                  child: CustomPaint(painter: _Miniature(mode)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? LucideIcons.circleCheck : LucideIcons.circle,
                  size: 15,
                  color: selected ? colors.primary : colors.outline,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: selected ? colors.primary : colors.onSurface,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Decorative miniature of the RoomSense sidebar, tiles and trend chart.
class _Miniature extends CustomPainter {
  const _Miniature(this.mode);
  final String mode;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 180, size.height / 106);
    void preview(bool dark) {
      final surface = Color(dark ? 0xff1a2030 : 0xffffffff);
      final muted = Color(dark ? 0xff39445c : 0xffdce4f2);
      final accent = Color(dark ? 0xff88aaff : 0xff3769ef);
      void box(
        double x,
        double y,
        double w,
        double h,
        Color color, [
        double r = 3,
      ]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          Paint()..color = color,
        );
      }

      box(0, 0, 180, 106, Color(dark ? 0xff25314b : 0xffdae7ff), 0);
      box(12, 11, 156, 85, Color(dark ? 0xff101521 : 0xfff3f6fc), 6);
      box(12, 11, 38, 85, surface, 5);
      box(19, 19, 6, 6, accent);
      box(28, 20, 16, 3, muted);
      for (var i = 0; i < 5; i++)
        box(19, 33 + i * 9, 24, 3, i == 0 ? accent : muted);
      box(58, 20, 37, 4, Color(dark ? 0xffb4c5dc : 0xff63748e));
      for (var i = 0; i < 3; i++) {
        box(58 + i * 35, 31, 31, 16, surface);
        box(
          62 + i * 35,
          35,
          5,
          5,
          [accent, const Color(0xff14b09f), const Color(0xff936aec)][i],
        );
        box(70 + i * 35, 36, 13, 3, muted);
      }
      box(58, 53, 101, 35, surface);
      final path = Path()
        ..moveTo(64, 77)
        ..cubicTo(80, 75, 78, 59, 93, 68)
        ..cubicTo(110, 81, 114, 58, 125, 65)
        ..cubicTo(139, 74, 142, 64, 153, 60);
      canvas.drawPath(
        path,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawPath(
        path
          ..lineTo(153, 83)
          ..lineTo(64, 83)
          ..close(),
        Paint()..color = accent.withValues(alpha: .11),
      );
    }

    preview(mode == 'dark');
    if (mode == 'system') {
      canvas.save();
      canvas.clipPath(
        Path()
          ..moveTo(105, 0)
          ..lineTo(180, 0)
          ..lineTo(180, 106)
          ..lineTo(75, 106)
          ..close(),
      );
      preview(true);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Miniature old) => mode != old.mode;
}

class MeasurementSettings extends StatelessWidget {
  const MeasurementSettings({super.key});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const GroupCard('Measurement units', [
        Pick('Temperature', Pref.temperature, {
          '°C': 'Celsius (°C)',
          '°F': 'Fahrenheit (°F)',
        }, icon: LucideIcons.thermometer),
        Pick(
          'Atmospheric pressure',
          Pref.pressure,
          {'hPa': 'hPa', 'kPa': 'kPa', 'inHg': 'inHg', 'mmHg': 'mmHg'},
          icon: LucideIcons.gauge,
          note: 'Saved for future sensors. The current devices do not measure pressure.',
        ),
        Pick(
          'Precision',
          Pref.decimals,
          {
            -1: 'Sensor default',
            0: 'Whole numbers',
            1: '1 decimal place',
            2: '2 decimal places',
          },
          note: 'Rounding affects display only. Thresholds use the original readings.',
        ),
      ]),
      gap,
      GroupCard('Reading preview', [
        for (final metric in Metric.values)
          SettingRow(
            metric.label,
            Text(
              context.display.format(
                metric,
                [22.4, 48.0, 720.0, 42.0][metric.index],
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
      ]),
    ],
  );
}

class RegionSettings extends StatelessWidget {
  const RegionSettings({super.key});
  @override
  Widget build(BuildContext context) => GroupCard('Language & region', [
    const Pick(
      'Language',
      Pref.language,
      {'system': 'System default', 'en': 'English', 'fr': 'Français'},
      icon: LucideIcons.languages,
      note: 'Unsupported system languages use English.',
    ),
    const Pick('Date format', Pref.date, {
      'system': 'System default',
      'dd/MM/yyyy': 'DD/MM/YYYY',
      'MM/dd/yyyy': 'MM/DD/YYYY',
      'yyyy-MM-dd': 'YYYY-MM-DD',
    }, icon: LucideIcons.calendarDays),
    const Pick('Time format', Pref.time, {
      'system': 'System default',
      '12': '12-hour',
      '24': '24-hour',
    }, icon: LucideIcons.clock),
    Pick('Time zone', Pref.zone, {
      for (final z in Pref.zone.choices!)
        z: z == 'system' ? 'System default' : z.replaceAll('_', ' '),
    }, icon: LucideIcons.globe),
    SettingRow(
      'Date and time preview',
      Text(
        context.display.timestamp(DateTime.now()),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    ),
  ]);
}
