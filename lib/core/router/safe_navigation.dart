import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Shared safe pop helper so nested/deep-linked screens never crash with
/// GoError("There is nothing to pop") when the GoRouter stack has depth 1.
extension SafeGoRouterX on BuildContext {
  void safePop({String fallback = '/ideas'}) {
    if (canPop()) {
      pop();
    } else {
      go(fallback);
    }
  }
}
