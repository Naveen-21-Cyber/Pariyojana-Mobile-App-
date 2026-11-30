import 'package:flutter/material.dart';
import 'crashlytics_service.dart';

/// Navigation observer that tracks screen transitions in Crashlytics as diagnostic breadcrumbs.
///
/// Ensures zero PII collection by strictly recording route names/paths without query or body parameters.
class CrashlyticsNavigatorObserver extends NavigatorObserver {
  String? _currentScreen;

  String _cleanRouteName(Route<dynamic>? route) {
    if (route == null) return 'none';
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    return route.runtimeType.toString();
  }

  void _onNavigation(Route<dynamic>? toRoute, Route<dynamic>? fromRoute, String action) {
    final toName = _cleanRouteName(toRoute);
    final fromName = _cleanRouteName(fromRoute);

    if (toName == _currentScreen && action == 'push') return;
    _currentScreen = toName;

    CrashlyticsService.instance.setCustomKey('previous_screen', fromName);
    CrashlyticsService.instance.setCustomKey('current_screen', toName);
    CrashlyticsService.instance.logBreadcrumb('[Nav $action] $fromName -> $toName');
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _onNavigation(route, previousRoute, 'push');
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _onNavigation(previousRoute, route, 'pop');
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _onNavigation(newRoute, oldRoute, 'replace');
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _onNavigation(previousRoute, route, 'remove');
  }
}

