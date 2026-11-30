import '../../../../core/database/database.dart';

/// Abstract repository for the Sovereign Vault.
///
/// All operations work on the shared [Ideas] table; the [isSovereign] flag
/// is the only distinguisher. This keeps encryption and storage uniform.
abstract class SovereignVaultRepository {
  /// Stream of all ideas where [Ideas.isSovereign] is true.
  Stream<List<Idea>> watchSovereignIdeas();

  /// Adds a new idea directly into the Sovereign Vault.
  Future<int> addSovereignIdea({required String content, required String category});

  /// Promotes an existing idea from the regular vault to the Sovereign Vault.
  Future<void> promoteToSovereign(int id);

  /// Demotes a sovereign idea back to the regular vault.
  Future<void> demoteFromSovereign(int id);

  /// Permanently deletes a sovereign idea.
  Future<void> deleteSovereignIdea(int id);
}
