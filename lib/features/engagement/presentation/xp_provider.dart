import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../streak/presentation/streak_provider.dart';
import '../../idea_vault/presentation/providers/idea_provider.dart'
    show ideasStreamProvider;
import '../data/xp_service.dart';

// ─── XP Service Provider ──────────────────────────────────────────────────────

final xpServiceProvider = Provider<XpService>((ref) {
  final streakRepo = ref.watch(streakRepositoryProvider);
  return XpService(streakRepo: streakRepo);
});

// ─── XP Snapshot Provider (derived from ideas stream + streak) ────────────────

final xpSnapshotProvider = FutureProvider<XpSnapshot>((ref) async {
  final service = ref.watch(xpServiceProvider);
  final ideasAsync = ref.watch(ideasStreamProvider);
  final ideaCount = ideasAsync.valueOrNull?.length ?? 0;
  return service.computeSnapshot(ideaCount);
});

