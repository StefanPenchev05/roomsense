import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:roomsense/features/alerts/presentation/alerts_page.dart';
import 'package:roomsense/features/analytics/presentation/analytics_page.dart';
import 'package:roomsense/features/devices/presentation/devices_page.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_page.dart';
import 'package:roomsense/features/overview/presentation/overview_page.dart';
import 'package:roomsense/features/rooms/presentation/rooms_page.dart';
import 'package:roomsense/features/settings/presentation/settings_page.dart';
import 'package:roomsense/features/system_health/presentation/system_health_page.dart';
import 'package:roomsense/features/teaching/presentation/teacher_page.dart';
import 'package:roomsense/features/users/presentation/users_page.dart';

import 'package:roomsense/features/recommendations/presentation/recommendation_page.dart';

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
    OverviewPage.title,
    OverviewPage(),
  ),
  monitoring(
    SectionGroup.workspace,
    LucideIcons.activity,
    'Live monitoring',
    MonitoringPage.title,
    MonitoringPage(),
  ),
  analytics(
    SectionGroup.workspace,
    LucideIcons.chartNoAxesCombined,
    'Analytics',
    AnalyticsPage.title,
    AnalyticsPage(),
  ),
  teaching(
    SectionGroup.workspace,
    LucideIcons.graduationCap,
    'Teacher preferences',
    TeacherPage.title,
    TeacherPage(),
    keywords: 'teaching classroom comfort priorities AHP cours salle',
  ),
  recommendations(
    SectionGroup.workspace,
    LucideIcons.listChecks,
    'Recommendations',
    RecommendationPage.title,
    RecommendationPage(),
    keywords: 'decision tree room classroom match comparison AHP arbre décision salle',
  ),
  rooms(
    SectionGroup.management,
    LucideIcons.doorOpen,
    'Rooms',
    RoomsPage.title,
    RoomsPage(),
  ),
  devices(
    SectionGroup.management,
    LucideIcons.cpu,
    'Devices',
    DevicesPage.title,
    DevicesPage(),
  ),
  alerts(
    SectionGroup.management,
    LucideIcons.bell,
    'Alerts',
    AlertsPage.title,
    AlertsPage(),
  ),
  health(
    SectionGroup.system,
    LucideIcons.heartPulse,
    'System health',
    SystemHealthPage.title,
    SystemHealthPage(),
  ),
  users(
    SectionGroup.system,
    LucideIcons.users,
    'Users & access',
    UsersPage.title,
    UsersPage(),
    keywords: 'management roles login',
  ),
  settings(
    SectionGroup.system,
    LucideIcons.settings,
    'Settings',
    SettingsPage.title,
    SettingsPage(),
  );

  const Section(
    this.group,
    this.icon,
    this.label,
    this.title,
    this.page, {
    this.keywords = '',
  });

  final SectionGroup group;
  final IconData icon;
  final String label;
  final String title;
  final Widget page;
  final String keywords;

  Permission get permission => switch (this) {
    overview => Permission.overview,
    monitoring => Permission.live,
    analytics => Permission.history,
    rooms => Permission.rooms,
    devices => Permission.devices,
    alerts => Permission.alerts,
    health => Permission.health,
    users => Permission.users,
    recommendations || teaching || settings => Permission.preferences,
  };
  bool visible(BuildContext context) => context.can(permission);

  bool matches(String query) {
    final text = '$label $title $keywords'.toLowerCase();
    return query
        .toLowerCase()
        .trim()
        .split(RegExp(r'[\s-]+'))
        .every(text.contains);
  }
}
