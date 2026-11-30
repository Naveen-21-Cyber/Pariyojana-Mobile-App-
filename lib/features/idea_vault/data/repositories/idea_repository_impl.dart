import 'dart:async';
import 'package:drift/drift.dart';
import '../../../../core/database/database.dart';
import '../../../../core/database/database_cache_service.dart';
import '../../../../core/home_widget/home_widget_service.dart';
import '../../domain/repositories/idea_repository.dart';

class IdeaRepositoryImpl implements IdeaRepository {
  final VelvetDatabase _db;
  final DatabaseCacheService? _cache;

  IdeaRepositoryImpl(this._db, [this._cache]);

  @override
  Stream<List<Idea>> watchIdeas() {
    // Exclude sovereign ideas — they are only visible inside SovereignVaultScreen
    // after biometric authentication. This keeps them hidden from the regular vault.
    return (_db.select(_db.ideas)
          ..where((t) => t.isSovereign.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  @override
  Future<int> insertIdea(IdeasCompanion idea) async {
    final id = await _db.into(_db.ideas).insert(idea);
    _cache?.invalidateTable('ideas');
    unawaited(HomeWidgetService.syncWithDatabase(_db));
    return id;
  }

  @override
  Future<bool> updateIdea(Idea idea) async {
    final res = await _db.update(_db.ideas).replace(idea);
    _cache?.invalidateTable('ideas');
    unawaited(HomeWidgetService.syncWithDatabase(_db));
    return res;
  }

  @override
  Future<bool> deleteIdea(int id) async {
    final count = await (_db.delete(_db.ideas)..where((tbl) => tbl.id.equals(id))).go();
    _cache?.invalidateTable('ideas');
    unawaited(HomeWidgetService.syncWithDatabase(_db));
    return count > 0;
  }
}
