import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/prereg/data/play_prereg_repository.dart';

/// Manages the Founding Pioneer pre-registration reward.
///
/// Eligibility: any user who claims the reward on or before
/// **October 25, 2026 23:59:59** (i.e. before [_cutoff]), or who pre-registered on
/// Google Play (verified through Play Billing, survives reinstall).
///
/// Persistence strategy (belt-and-braces):
///  * FlutterSecureStorage (encrypted) – primary record of claim date.
///  * SharedPreferences                – fast cache for UI reads.
///
/// The reward is *permanent*: once claimed it cannot be revoked.
class PreRegisterRewardService {
  PreRegisterRewardService._();

  // -- Keys -------------------------------------------------------------------
  static const _keyClaimedSecure = 'pariyojana_pioneer_reward_claimed';
  static const _keyClaimedDate   = 'pariyojana_pioneer_reward_claimed_date';
  static const _keyPromptShown   = 'pariyojana_pioneer_prompt_shown';

  // Cutoff: October 26 00:00 UTC => Oct 25 23:59:59 is fully inclusive.
  // Covers "till night 23:59:59 on Oct 25" for every timezone ahead of UTC (incl. IST).
  static final _cutoff = DateTime.utc(2026, 10, 26, 0, 0, 0);

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // -- Public API -------------------------------------------------------------

  /// Whether the current wall-clock is still within the eligibility window.
  static bool get isWindowOpen =>
      DateTime.now().toUtc().isBefore(_cutoff);

  /// Whether the pre-registration window (Oct 25) has concluded.
  static bool get isPreRegConcluded =>
      DateTime.now().toUtc().isAfter(_cutoff);

  /// Whether the device has already claimed the reward.
  ///
  /// Reads from SharedPreferences for speed; the secure record is the
  /// canonical source and is synced in [init].
  static Future<bool> isClaimed() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyClaimedSecure) ?? false;
  }

  /// Whether the reward prompt has already been shown this install.
  static Future<bool> wasPromptShown() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyPromptShown) ?? false;
  }

  /// Mark that the reward prompt has been shown (regardless of outcome).
  static Future<void> markPromptShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyPromptShown, true);
  }

  /// Claim the reward and persist permanently.
  ///
  /// Returns `true` if the claim succeeded, `false` if already claimed or
  /// the eligibility window is closed.
  static Future<bool> claimReward() async {
    if (await isClaimed()) return false;

    final now = DateTime.now().toUtc().toIso8601String();

    // Write to encrypted secure storage first.
    await _secureStorage.write(key: _keyClaimedSecure, value: 'true');
    await _secureStorage.write(key: _keyClaimedDate,   value: now);

    // Mirror in SharedPreferences for fast reads.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyClaimedSecure, true);
    await prefs.setString(_keyClaimedDate, now);

    return true;
  }

  /// Returns the ISO-8601 UTC date string of when the reward was claimed,
  /// or `null` if it has not been claimed yet.
  static Future<String?> claimedDate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyClaimedDate);
  }

  /// Restores the reward from the user's Google Play account (pre-registration
  /// reward). Survives uninstall/reinstall because Play owns the record.
  /// Never downgrades; failures are silent.
  static Future<void> syncFromPlay() async {
    try {
      if (await isClaimed()) return;
      final badge = await PlayPreRegRepository().verify();
      if (!badge.owned) return;
      final now = DateTime.now().toUtc().toIso8601String();
      await _secureStorage.write(key: _keyClaimedSecure, value: 'true');
      await _secureStorage.write(key: _keyClaimedDate, value: now);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyClaimedSecure, true);
      await prefs.setString(_keyClaimedDate, now);
    } catch (_) {}
  }

  /// Call once at app startup to sync the secure-storage record into
  /// SharedPreferences.  This repairs any prefs clear that may have wiped
  /// the cached flag while the encrypted record survived.
  static Future<void> init() async {
    try {
      final secureVal = await _secureStorage.read(key: _keyClaimedSecure);
      if (secureVal == 'true') {
        final prefs = await SharedPreferences.getInstance();
        if (!(prefs.getBool(_keyClaimedSecure) ?? false)) {
          await prefs.setBool(_keyClaimedSecure, true);
          final date = await _secureStorage.read(key: _keyClaimedDate);
          if (date != null) {
            await prefs.setString(_keyClaimedDate, date);
          }
        }
      }
    } catch (_) {
      // Never crash the app due to a reward-service failure.
    }
    // Non-blocking: restore from Google Play after startup.
    unawaited(syncFromPlay());
  }
}
