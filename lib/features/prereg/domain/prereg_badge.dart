/// Founder badge granted to everyone who pre-registered on Google Play
/// between 11 Oct and 25 Oct 2026 (inclusive).
///
/// The source of truth is the Google account's Play purchase history
/// (pre-registration reward = one-time in-app product), so it survives
/// uninstall / reinstall / device change. Local storage is only a cache.
class PreRegBadge {
  const PreRegBadge({required this.owned, this.verifiedAt});

  static const none = PreRegBadge(owned: false);

  /// Play Console one-time product used as the pre-registration reward.
  /// ASSUMPTION: create this exact product ID in Play Console and attach it
  /// as the pre-registration reward.
  static const productId = 'prereg_founder_badge_2026';

  /// Last day (inclusive) of the pre-registration window.
  static final DateTime windowEnd = DateTime.utc(2026, 10, 25, 23, 59, 59);

  final bool owned;
  final DateTime? verifiedAt;

  PreRegBadge copyWith({bool? owned, DateTime? verifiedAt}) => PreRegBadge(
        owned: owned ?? this.owned,
        verifiedAt: verifiedAt ?? this.verifiedAt,
      );
}
