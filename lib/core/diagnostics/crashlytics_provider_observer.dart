import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'crashlytics_service.dart';

/// Riverpod ProviderObserver that logs provider errors and transitions to Crashlytics.
///
/// Designed with zero PII: only captures the provider name/type and sanitized error messages.
class CrashlyticsProviderObserver extends ProviderObserver {
  const CrashlyticsProviderObserver();

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    super.providerDidFail(provider, error, stackTrace, container);

    final providerName = provider.name ?? provider.runtimeType.toString();

    // Suppress benign font network errors
    if (CrashlyticsService.isBenignFontNetworkError(error)) {
      return;
    }

    CrashlyticsService.instance.setCustomKey('failing_provider', providerName);
    CrashlyticsService.instance.logBreadcrumb('[Riverpod Fail] Provider: $providerName');
    CrashlyticsService.instance.recordSafeError(
      error,
      stackTrace,
      fatal: false,
      reason: 'Riverpod Provider Exception in $providerName',
    );
  }
}

