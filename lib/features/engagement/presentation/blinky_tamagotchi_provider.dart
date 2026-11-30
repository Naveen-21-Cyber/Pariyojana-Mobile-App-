// lib/features/engagement/presentation/blinky_tamagotchi_provider.dart
// PARIYOJANA â€” Blinky Tamagotchi Riverpod State Management

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/blinky_tamagotchi_models.dart';
import '../data/blinky_tamagotchi_repository.dart';
import '../../../core/sounds/sound_service.dart';
import 'xp_provider.dart';

final sharedPreferencesProvider = FutureProvider<SharedPreferences>((ref) async {
  return await SharedPreferences.getInstance();
});

final blinkyRepositoryProvider = Provider<BlinkyTamagotchiRepository?>((ref) {
  final prefsAsync = ref.watch(sharedPreferencesProvider);
  return prefsAsync.when(
    data: (prefs) => BlinkyTamagotchiRepository(prefs),
    loading: () => null,
    error: (_, __) => null,
  );
});

class BlinkyTamagotchiNotifier extends StateNotifier<BlinkyTamagotchiState> {
  final Ref _ref;
  BlinkyTamagotchiRepository? _repo;

  BlinkyTamagotchiNotifier(this._ref) : super(const BlinkyTamagotchiState()) {
    unawaited(_init());
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _repo = BlinkyTamagotchiRepository(prefs);
    state = _repo!.loadState();
  }

  Future<bool> feed({int boost = 35}) async {
    if (_repo == null) return false;
    if (!state.canFeed) return false;
    await HapticFeedback.mediumImpact();
    final updated = await _repo!.feed(state, boost: boost);
    state = updated;

    // Audio cue
    try {
      final sound = _ref.read(soundServiceProvider);
      await sound.playSuccess();
    } catch (_) {}
    // XP reward for feeding
    try {
      await _ref.read(xpServiceProvider).recordSprint();
      _ref.invalidate(xpSnapshotProvider);
    } catch (_) {}
    return true;
  }

  Future<void> pet() async {
    if (_repo == null) return;
    await HapticFeedback.lightImpact();
    final updated = await _repo!.pet(state);
    state = updated;

    try {
      final sound = _ref.read(soundServiceProvider);
      await sound.playTap();
    } catch (_) {}
  }

  Future<void> checkIn({
    required String mood,
    required String focusGoal,
  }) async {
    if (_repo == null) return;
    await HapticFeedback.heavyImpact();
    final updated = await _repo!.checkIn(state, mood: mood, focusGoal: focusGoal);
    state = updated;

    try {
      final sound = _ref.read(soundServiceProvider);
      await sound.playPresetSound(2); // Fanfare sound
    } catch (_) {}
    // XP reward for daily check-in
    try {
      await _ref.read(xpServiceProvider).recordSprint();
      _ref.invalidate(xpSnapshotProvider);
    } catch (_) {}
  }

  void clearExcited() {
    if (state.isExcited) {
      state = state.copyWith(isExcited: false);
    }
  }
}

final blinkyTamagotchiProvider =
    StateNotifierProvider<BlinkyTamagotchiNotifier, BlinkyTamagotchiState>((ref) {
  return BlinkyTamagotchiNotifier(ref);
});

