import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:logger/logger.dart';

import '../domain/prereg_badge.dart';
import '../domain/prereg_repository.dart';

/// Verifies the badge through Google Play Billing (restore purchases).
/// Works for any user with a Google Play account on the device, regardless of
/// how they sign in inside the app.
class PlayPreRegRepository implements PreRegRepository {
  PlayPreRegRepository({
    InAppPurchase? iap,
    FlutterSecureStorage? storage,
    Logger? logger,
    this.timeout = const Duration(seconds: 12),
  })  : _iap = iap,
        _storage = storage ?? const FlutterSecureStorage(),
        _log = logger ?? Logger();

  static const _ownedKey = 'prereg_badge_owned_v1';
  static const _verifiedAtKey = 'prereg_badge_verified_at_v1';

  final InAppPurchase? _iap;
  final FlutterSecureStorage _storage;
  final Logger _log;
  final Duration timeout;

  @override
  Future<PreRegBadge> cached() async {
    try {
      final owned = await _storage.read(key: _ownedKey) == '1';
      final at = await _storage.read(key: _verifiedAtKey);
      return PreRegBadge(
        owned: owned,
        verifiedAt: at == null ? null : DateTime.tryParse(at),
      );
    } catch (e) {
      _log.w('Pre-reg cache read failed: ${e.runtimeType}');
      return PreRegBadge.none;
    }
  }

  @override
  Future<PreRegBadge> verify() async {
    final current = await cached();
    try {
      final iap = _iap ?? InAppPurchase.instance;
      if (!await iap.isAvailable()) return current;

      final completer = Completer<bool>();
      late final StreamSubscription<List<PurchaseDetails>> sub;
      sub = iap.purchaseStream.listen((purchases) async {
        for (final p in purchases) {
          if (p.productID != PreRegBadge.productId) continue;
          if (p.status == PurchaseStatus.restored ||
              p.status == PurchaseStatus.purchased) {
            if (p.pendingCompletePurchase) {
              await iap.completePurchase(p);
            }
            if (!completer.isCompleted) completer.complete(true);
          }
        }
      });

      await iap.restorePurchases();
      final owned =
          await completer.future.timeout(timeout, onTimeout: () => false);
      await sub.cancel();

      // Never downgrade: a miss (offline / timeout) must not remove the badge.
      if (owned && !current.owned) {
        final now = DateTime.now().toUtc();
        await _storage.write(key: _ownedKey, value: '1');
        await _storage.write(
            key: _verifiedAtKey, value: now.toIso8601String());
        return PreRegBadge(owned: true, verifiedAt: now);
      }
      return current;
    } catch (e) {
      _log.w('Pre-reg verification failed: ${e.runtimeType}');
      return current;
    }
  }
}
