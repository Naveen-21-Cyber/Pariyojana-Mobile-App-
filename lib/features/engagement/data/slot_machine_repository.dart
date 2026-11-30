// lib/features/engagement/data/slot_machine_repository.dart
// PARIYOJANA — Idea Slot Machine Repository
//
// Architecture: Clean Architecture — Data layer.
// Persists spin state via SharedPreferences (non-sensitive metadata only).

import 'package:shared_preferences/shared_preferences.dart';
import '../domain/slot_machine_models.dart';

class SlotMachineRepository {
  static const _keyLastSpinDate = 'slot_last_spin_date';
  static const _keyTotalSpins = 'slot_total_spins';
  static const _keyJackpotCount = 'slot_jackpot_count';

  Future<SlotMachineState> readState() async {
    final prefs = await SharedPreferences.getInstance();
    final lastSpinStr = prefs.getString(_keyLastSpinDate);
    final totalSpins = prefs.getInt(_keyTotalSpins) ?? 0;
    final jackpotCount = prefs.getInt(_keyJackpotCount) ?? 0;

    DateTime? lastSpinDate;
    if (lastSpinStr != null) {
      lastSpinDate = DateTime.tryParse(lastSpinStr);
    }

    return SlotMachineState(
      lastSpinDate: lastSpinDate,
      totalSpins: totalSpins,
      jackpotCount: jackpotCount,
    );
  }

  Future<void> recordSpin({required bool isJackpot}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toIso8601String();
    final total = (prefs.getInt(_keyTotalSpins) ?? 0) + 1;
    final jackpots =
        (prefs.getInt(_keyJackpotCount) ?? 0) + (isJackpot ? 1 : 0);

    await prefs.setString(_keyLastSpinDate, now);
    await prefs.setInt(_keyTotalSpins, total);
    await prefs.setInt(_keyJackpotCount, jackpots);
  }
}

