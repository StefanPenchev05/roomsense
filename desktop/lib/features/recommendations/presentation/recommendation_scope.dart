import 'package:flutter/widgets.dart';

import '../application/recommendation_session.dart';

class RecommendationScope extends InheritedWidget {
  const RecommendationScope({
    super.key,
    required this.session,
    required super.child,
  });
  final RecommendationSession session;
  static RecommendationSession of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<RecommendationScope>()!
      .session;
  @override
  bool updateShouldNotify(RecommendationScope oldWidget) =>
      oldWidget.session != session;
}
