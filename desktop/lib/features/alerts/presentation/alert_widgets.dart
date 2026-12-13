import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'alert_controller.dart';

const space = SizedBox(height:16);

extension SeverityStyle on Severity {
  IconData get icon => switch(this){
    Severity.critical=>LucideIcons.circleAlert,
    Severity.warning=>LucideIcons.triangleAlert,
    Severity.info=>LucideIcons.info,
  };
  Color ink(BuildContext context)=>this==Severity.info? Theme.of(context).colorScheme.primary : condition.ink(context);
}

String association(BuildContext context,Finding f) => [
  f.roomName ?? context.tr(f.deviceId==null?'Infrastructure':'Unassigned'),
  ?f.deviceId, ?f.sensor,
].join(' · ');

String measurement(BuildContext context, Finding f) {
  final m=f.metric;
  if(m==null) return context.tr(f.type.label);
  final display=context.display;
  if(f.value==null) return context.tr('Unavailable');
  final value=display.format(m,f.value!);
  if(f.limit==null) return value;
  return '$value  ${f.low ? '<' : '≥'}  ${display.format(m,f.limit!)}';
}

String elapsed(BuildContext context,Duration d) {
  if(d.inDays>0) return context.tr('{0}d {1}h',{'0':d.inDays,'1':d.inHours%24});
  if(d.inHours>0) return '${d.inHours} h ${d.inMinutes%60} min';
  if(d.inMinutes>0) return '${d.inMinutes} min ${d.inSeconds%60} s';
  return '${d.isNegative?0:d.inSeconds} s';
}

class SeverityTag extends StatelessWidget {
  const SeverityTag(this.level,{super.key});
  final Severity level;
  @override
  Widget build(BuildContext context) {
    final color=level.ink(context);
    return Container(
      padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
      decoration:BoxDecoration(color:color.withValues(alpha:.1),borderRadius:BorderRadius.circular(9)),
      child:Row(mainAxisSize:MainAxisSize.min,children:[
        Icon(level.icon,size:15,color:color),const SizedBox(width:6),
        Flexible(child:Text(context.tr(level.label),style:Theme.of(context).textTheme.labelMedium?.copyWith(color:color))),
      ]),
    );
  }
}

class AlertEmpty extends StatelessWidget {
  const AlertEmpty(this.text,{super.key,this.icon=LucideIcons.circleCheck,this.action});
  final String text;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context)=>Padding(
    padding:const EdgeInsets.symmetric(vertical:40,horizontal:12),
    child:Column(children:[
      Icon(icon,size:30,color:Theme.of(context).colorScheme.primary),
      space,
      Text(context.tr(text),style:Theme.of(context).textTheme.titleMedium,textAlign:TextAlign.center),
      ?action,
    ]),
  );
}

Future<bool> saveAlertChange(BuildContext context,Future<bool> change) async {
  final ok=await change;
  if(context.mounted && !ok) {
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content:Text(context.tr('Couldn’t save changes. Try again.'))));
  }
  return ok;
}
