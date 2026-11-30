// lib/features/engagement/presentation/slot_machine_provider.dart
// PARIYOJANA — Idea Slot Machine Provider
//
// Architecture: Clean Architecture — Presentation layer (Riverpod).

import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/slot_machine_repository.dart';
import '../domain/slot_machine_models.dart';

// ─── Repository provider ───────────────────────────────────────────────────

final slotMachineRepositoryProvider = Provider<SlotMachineRepository>(
  (_) => SlotMachineRepository(),
);

// ─── State provider ────────────────────────────────────────────────────────

final slotMachineStateProvider =
    AsyncNotifierProvider<SlotMachineNotifier, SlotMachineState>(
  SlotMachineNotifier.new,
);

// ─── Reel content tables ────────────────────────────────────────────────────

/// Domain reel — broad area of work.
const _domainSymbols = [
  ReelSymbol('AI', 'AI / ML'),
  ReelSymbol('APP', 'Mobile Apps'),
  ReelSymbol('WEB', 'Web'),
  ReelSymbol('EDU', 'EdTech'),
  ReelSymbol('JOB', 'Career'),
  ReelSymbol('LAB', 'Research'),
  ReelSymbol('MED', 'Health'),
  ReelSymbol('FIN', 'FinTech'),
  ReelSymbol('PLAY', 'Gaming'),
  ReelSymbol('1D', 'Sustainability'),
  ReelSymbol('SEC', 'Security'),
  ReelSymbol('DATA', 'Analytics'),
];

/// Category reel — what problem or domain within the area.
const _categorySymbols = [
  ReelSymbol('FAST', 'Automation'),
  ReelSymbol('TEAM', 'Collaboration'),
  ReelSymbol('UP', 'Growth'),
  ReelSymbol('GOAL', 'Personalization'),
  ReelSymbol('SEC', 'Privacy'),
  ReelSymbol('GO', 'Speed'),
  ReelSymbol('MIND', 'Intelligence'),
  ReelSymbol('IDEA', 'Discovery'),
  ReelSymbol('LINK', 'Integration'),
  ReelSymbol('GIFT', 'Rewards'),
  ReelSymbol('LIVE', 'Real-Time'),
  ReelSymbol('GLOBE', 'Scale'),
];

/// Modifier reel — how / what angle to approach it.
const _modifierSymbols = [
  ReelSymbol('LITE', 'Lightweight'),
  ReelSymbol('ML', 'Predictive'),
  ReelSymbol('UI', 'Beautiful'),
  ReelSymbol('SYS', 'Offline-First'),
  ReelSymbol('TEAM', 'Community-Driven'),
  ReelSymbol('SYNC', 'Subscription-Free'),
  ReelSymbol('BETA', 'Experimental'),
  ReelSymbol('21D', 'Gamified'),
  ReelSymbol('DARK', 'Minimal'),
  ReelSymbol('FAST', 'Blazing Fast'),
  ReelSymbol('OPEN', 'Open Source'),
  ReelSymbol('PKG', 'All-in-One'),
];

/// 777 jackpot — special rare symbol on all three reels simultaneously.
const _jackpotSymbol = ReelSymbol('777', 'JACKPOT');

// ─── Notifier ──────────────────────────────────────────────────────────────

class SlotMachineNotifier extends AsyncNotifier<SlotMachineState> {
  SlotMachineRepository get _repo => ref.read(slotMachineRepositoryProvider);
  final _rng = Random.secure();

  @override
  Future<SlotMachineState> build() => _repo.readState();

  /// Spins the slot machine, returns a [SpinResult] or null if already spun today.
  Future<SpinResult?> spin({
    List<String> recentCategories = const [],
  }) async {
    final current = await future;
    if (!current.canSpinToday) return null;

    // 2.5% jackpot chance (Skinner VR magic number — not so rare as to feel impossible)
    final isJackpot = _rng.nextDouble() < 0.025;

    SpinResult result;
    if (isJackpot) {
      result = const SpinResult(
        domain: _jackpotSymbol,
        category: _jackpotSymbol,
        modifier: _jackpotSymbol,
        isJackpot: true,
      );
    } else {
      // Personalization: bias toward categories the user has recent activity in
      result = SpinResult(
        domain: _pickWeighted(_domainSymbols, recentCategories),
        category: _pick(_categorySymbols),
        modifier: _pick(_modifierSymbols),
      );
    }

    await _repo.recordSpin(isJackpot: isJackpot);

    final newState = current.copyWith(
      lastSpinDate: DateTime.now(),
      spinsUsedToday: 1,
      totalSpins: current.totalSpins + 1,
      jackpotCount: current.jackpotCount + (isJackpot ? 1 : 0),
    );
    state = AsyncValue.data(newState);

    return result;
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  ReelSymbol _pick(List<ReelSymbol> symbols) =>
      symbols[_rng.nextInt(symbols.length)];

  /// Biases toward symbols matching recent user categories.
  /// If no match, falls back to random.
  ReelSymbol _pickWeighted(
    List<ReelSymbol> symbols,
    List<String> recentCategories,
  ) {
    if (recentCategories.isEmpty) return _pick(symbols);

    // Normalize recent categories to lowercase words
    final recentWords =
        recentCategories.map((s) => s.toLowerCase()).toList();

    // Find candidates that match any recent category keyword
    final candidates = symbols.where((s) {
      final label = s.label.toLowerCase();
      return recentWords.any((w) => label.contains(w) || w.contains(label));
    }).toList();

    if (candidates.isNotEmpty) {
      return candidates[_rng.nextInt(candidates.length)];
    }
    return _pick(symbols);
  }
}

