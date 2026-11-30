import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/database.dart';
import '../domain/sovereign_vault_repository.dart';

class SovereignVaultRepositoryImpl implements SovereignVaultRepository {
  SovereignVaultRepositoryImpl(this._db);

  final VelvetDatabase _db;

  @override
  Stream<List<Idea>> watchSovereignIdeas() => (_db.select(_db.ideas)
        ..where((t) => t.isSovereign.equals(true))
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();

  @override
  Future<int> addSovereignIdea({
    required String content,
    required String category,
  }) =>
      _db.into(_db.ideas).insert(
            IdeasCompanion.insert(
              content: content,
              category: category,
              isSovereign: const Value(true),
            ),
          );

  @override
  Future<void> promoteToSovereign(int id) async {
    await (_db.update(_db.ideas)..where((t) => t.id.equals(id))).write(
      const IdeasCompanion(isSovereign: Value(true)),
    );
  }

  @override
  Future<void> demoteFromSovereign(int id) async {
    await (_db.update(_db.ideas)..where((t) => t.id.equals(id))).write(
      const IdeasCompanion(isSovereign: Value(false)),
    );
  }

  @override
  Future<void> deleteSovereignIdea(int id) async {
    await (_db.delete(_db.ideas)..where((t) => t.id.equals(id))).go();
  }
}

// ── Riverpod provider ──────────────────────────────────────────────────────────

final sovereignVaultRepositoryProvider = Provider<SovereignVaultRepository>((ref) {
  final db = ref.watch(requiredDatabaseProvider);
  return SovereignVaultRepositoryImpl(db);
});
