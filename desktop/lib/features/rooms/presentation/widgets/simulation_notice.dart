import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../room_scope.dart';

class SimulationNotice extends StatelessWidget {
  const SimulationNotice({super.key});
  @override
  Widget build(BuildContext context) => Panel(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          context.tr(
            'This scenario hides saved rooms or devices. Editing resumes live simulation.',
          ),
        ),
        TextButton(
          onPressed: RoomScope.of(context).resumeSimulation,
          child: Text(context.tr('Return to live simulation')),
        ),
      ],
    ),
  );
}
