import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum SectionGroup {
  workspace('Workspace'),
  management('Management'),
  system('System');

  const SectionGroup(this.label);
  final String label;
}

/// The sidebar, quick switcher and page header share these destinations.
enum Section {
  overview(
    SectionGroup.workspace,
    LucideIcons.layoutDashboard,
    'Overview',
    'Overview dashboard',
    'Check room conditions, device status, and active alerts across your building.',
  ),
  monitoring(
    SectionGroup.workspace,
    LucideIcons.activity,
    'Live monitoring',
    'Real-time monitoring',
    'Follow temperature, humidity, CO₂, and sound levels as sensors report new readings.',
  ),
  analytics(
    SectionGroup.workspace,
    LucideIcons.chartNoAxesCombined,
    'Analytics',
    'Historical data and analytics',
    'Explore past measurements and compare trends across rooms and time periods.',
  ),
  rooms(
    SectionGroup.management,
    LucideIcons.doorOpen,
    'Rooms',
    'Room management',
    'Organize your rooms and see which sensors are assigned to each space.',
  ),
  devices(
    SectionGroup.management,
    LucideIcons.cpu,
    'Devices',
    'IoT device management',
    'Register sensor nodes, assign them to rooms, and check their connections.',
  ),
  alerts(
    SectionGroup.management,
    LucideIcons.bell,
    'Alerts',
    'Alerts and notifications',
    'Review changes in room conditions and choose which events should trigger a notification.',
  ),
  health(
    SectionGroup.system,
    LucideIcons.heartPulse,
    'System health',
    'System health',
    'Check the Raspberry Pi server, its services, and the connections to your sensor network.',
  ),
  users(
    SectionGroup.system,
    LucideIcons.users,
    'Users & access',
    'Users and authentication',
    'Manage user accounts, sign-in permissions, and access to RoomSense.',
    keywords: 'management roles login',
  ),
  settings(
    SectionGroup.system,
    LucideIcons.settings,
    'Settings',
    'Application settings',
    'Choose display preferences, measurement units, and connection settings for RoomSense.',
  );

  const Section(
    this.group,
    this.icon,
    this.label,
    this.title,
    this.description, {
    this.keywords = '',
  });

  final SectionGroup group;
  final IconData icon;
  final String label;
  final String title;
  final String description;
  final String keywords;

  bool matches(String query) {
    final text = '$label $title $keywords'.toLowerCase();
    return query
        .toLowerCase()
        .trim()
        .split(RegExp(r'[\s-]+'))
        .every(text.contains);
  }
}
