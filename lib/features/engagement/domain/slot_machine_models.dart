// lib/features/engagement/domain/slot_machine_models.dart
// PARIYOJANA — Idea Slot Machine Domain Models
//
// Architecture: Clean Architecture — Domain layer.
// No Flutter imports — pure Dart.

/// A single slot reel symbol.
class ReelSymbol {
  final String label;
  final String emoji;

  const ReelSymbol(this.emoji, this.label);
}

/// Three reel results combined into one spin result.
class SpinResult {
  final ReelSymbol domain;
  final ReelSymbol category;
  final ReelSymbol modifier;
  final bool isJackpot; // 777 — all three are "JACKPOT" symbols

  const SpinResult({
    required this.domain,
    required this.category,
    required this.modifier,
    this.isJackpot = false,
  });

  /// The generated idea prompt from the three reels.
  String get ideaPrompt =>
      '${domain.emoji} ${domain.label} × ${category.emoji} ${category.label} → ${modifier.emoji} ${modifier.label}';

  /// Full human-readable idea sentence.
  String get ideaSentence =>
      'What if you built a ${modifier.label.toLowerCase()} solution '
      'in the ${domain.label.toLowerCase()} space '
      'focused on ${category.label.toLowerCase()}?';
}

/// Stored state for the daily spin limit.
class SlotMachineState {
  final DateTime? lastSpinDate;
  final int spinsUsedToday; // max 1
  final int totalSpins;
  final int jackpotCount;

  const SlotMachineState({
    this.lastSpinDate,
    this.spinsUsedToday = 0,
    this.totalSpins = 0,
    this.jackpotCount = 0,
  });

  bool get canSpinToday {
    if (lastSpinDate == null) return true;
    final today = DateTime.now();
    final last = lastSpinDate!;
    return !(last.year == today.year &&
        last.month == today.month &&
        last.day == today.day);
  }

  SlotMachineState copyWith({
    DateTime? lastSpinDate,
    int? spinsUsedToday,
    int? totalSpins,
    int? jackpotCount,
  }) =>
      SlotMachineState(
        lastSpinDate: lastSpinDate ?? this.lastSpinDate,
        spinsUsedToday: spinsUsedToday ?? this.spinsUsedToday,
        totalSpins: totalSpins ?? this.totalSpins,
        jackpotCount: jackpotCount ?? this.jackpotCount,
      );
}

