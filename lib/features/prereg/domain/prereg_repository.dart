import 'prereg_badge.dart';

abstract class PreRegRepository {
  /// Cached value (fast, offline). Never the authority.
  Future<PreRegBadge> cached();

  /// Asks Google Play whether this Google account holds the reward.
  /// Once true, the result is cached and never downgraded to false by a
  /// failed / offline check.
  Future<PreRegBadge> verify();
}
