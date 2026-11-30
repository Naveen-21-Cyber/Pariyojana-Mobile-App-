import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/database.dart';
import '../data/sovereign_vault_repository_impl.dart';

/// Streams the live list of sovereign ideas.
final sovereignIdeasProvider = StreamProvider<List<Idea>>((ref) {
  return ref.watch(sovereignVaultRepositoryProvider).watchSovereignIdeas();
});

// ── Async action providers ─────────────────────────────────────────────────────

/// Adds a new idea directly into the Sovereign Vault.
/// Usage: `ref.read(addSovereignIdeaProvider).call(content, category)`
final addSovereignIdeaProvider = Provider<Future<int> Function(String, String)>((ref) {
  final repo = ref.watch(sovereignVaultRepositoryProvider);
  return (content, category) => repo.addSovereignIdea(content: content, category: category);
});

/// Promotes an existing idea to the Sovereign Vault.
final promoteToSovereignProvider = Provider<Future<void> Function(int)>((ref) {
  final repo = ref.watch(sovereignVaultRepositoryProvider);
  return (id) => repo.promoteToSovereign(id);
});

/// Demotes a sovereign idea back to the regular vault.
final demoteFromSovereignProvider = Provider<Future<void> Function(int)>((ref) {
  final repo = ref.watch(sovereignVaultRepositoryProvider);
  return (id) => repo.demoteFromSovereign(id);
});

/// Permanently deletes a sovereign idea.
final deleteSovereignIdeaProvider = Provider<Future<void> Function(int)>((ref) {
  final repo = ref.watch(sovereignVaultRepositoryProvider);
  return (id) => repo.deleteSovereignIdea(id);
});
