import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/database.dart';
import '../../../../core/database/database_cache_service.dart';
import '../../data/repositories/idea_repository_impl.dart';
import '../../domain/repositories/idea_repository.dart';

final ideaRepositoryProvider = Provider<IdeaRepository>((ref) {
  final db = ref.watch(requiredDatabaseProvider);
  final cache = ref.watch(databaseCacheServiceProvider);
  return IdeaRepositoryImpl(db, cache);
});

   final ideasStreamProvider = StreamProvider<List<Idea>>((ref) {
     final repo = ref.watch(ideaRepositoryProvider);
     return repo.watchIdeas();
   });
   
