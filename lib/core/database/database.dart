import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import '../security/auth_service.dart';
part 'database.g.dart';

/// Ensures SQLCipher native library is linked across all isolates and background workers.
void ensureSqlCipherInitialized() {
  if (!kIsWeb && Platform.isAndroid) {
    try {
      open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
    } catch (_) {}
  }
}

class Ideas extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get content => text()();
  TextColumn get category => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isPromoted => boolean().withDefault(const Constant(false))();
  // Sovereign Vault: when true, idea is hidden from the regular vault and only
  // accessible after biometric authentication in the Sovereign Vault.
  BoolColumn get isSovereign => boolean().withDefault(const Constant(false))();
}

class ActivityLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get category => text()();
  TextColumn get description => text()();
  DateTimeColumn get timestamp => dateTime().withDefault(currentDateAndTime)();
}

class Projects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get techStack => text().nullable()();
  TextColumn get status => text()();
  TextColumn get priority => text()();
  TextColumn get tags => text().nullable()();
  IntColumn get originIdeaId => integer().nullable().references(Ideas, #id, onDelete: KeyAction.setNull)();

  TextColumn get storageOs => text().nullable()();
  TextColumn get storageDrive => text().nullable()();
  TextColumn get storagePath => text().nullable()();
  TextColumn get storageSubfoldersJson => text().nullable()();
  TextColumn get backupPath => text().nullable()();
  TextColumn get storageChecksum => text().nullable()();

  DateTimeColumn get deadline => dateTime().nullable()();
  TextColumn get repoUrl => text().nullable()();
  TextColumn get notes => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
}

class ProjectTasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  // Nullable FK — SET NULL on parent delete so tasks survive project deletion.
  IntColumn get projectId => integer().nullable().references(Projects, #id, onDelete: KeyAction.setNull)();
  TextColumn get title => text()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  List<Set<Column>> get indexes => [{projectId}];
}

class ResearchPapers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get abstractId => text().nullable()();
  TextColumn get status => text()();
  TextColumn get coAuthors => text().nullable()();
  TextColumn get paperLink => text().nullable()();
  IntColumn get citationCount => integer().withDefault(const Constant(0))();
  IntColumn get projectId => integer().nullable().references(Projects, #id, onDelete: KeyAction.setNull)();

  TextColumn get targetVenue => text().nullable()();
  DateTimeColumn get submissionDeadline => dateTime().nullable()();
  TextColumn get keywords => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  List<Set<Column>> get indexes => [{projectId}, {status}];
}

class ResearchRevisions extends Table {
  IntColumn get id => integer().autoIncrement()();
  // Nullable FK — SET NULL on parent delete so revisions survive paper deletion.
  IntColumn get paperId => integer().nullable().references(ResearchPapers, #id, onDelete: KeyAction.setNull)();
  TextColumn get note => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  List<Set<Column>> get indexes => [{paperId}];
}

class JobApplications extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get company => text()();
  TextColumn get role => text()();
  TextColumn get status => text()();
  TextColumn get jdSnapshot => text().nullable()();
  TextColumn get resumeVersion => text().nullable()();
  TextColumn get coverLetter => text().nullable()();
  TextColumn get outreachChannel => text().nullable()();
  DateTimeColumn get followUpDate => dateTime().nullable()();
  IntColumn get projectId => integer().nullable().references(Projects, #id, onDelete: KeyAction.setNull)();

  TextColumn get salaryTarget => text().nullable()();
  TextColumn get jobUrl => text().nullable()();
  TextColumn get contactPerson => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  List<Set<Column>> get indexes => [{projectId}, {status}];
}

@DriftDatabase(tables: [Ideas, ActivityLogs, Projects, ProjectTasks, ResearchPapers, ResearchRevisions, JobApplications])
class VelvetDatabase extends _$VelvetDatabase {
  VelvetDatabase(super.e);

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _setupFtsTables(m);
          await _setupIndices(m);
        },
        onUpgrade: (m, from, to) async {
          Future<void> safeAddColumn(dynamic table, dynamic column) async {
            try {
              await m.addColumn(table, column);
            } catch (e) {
              if (e.toString().toLowerCase().contains('duplicate column name')) {
                debugPrint('[DB Migration] Column already exists, skipping: $e');
              } else {
                rethrow;
              }
            }
          }

          try {
            if (from < 2) {
              await safeAddColumn(projects, projects.description);
              await safeAddColumn(projects, projects.techStack);
            }
            if (from < 3) {
              await safeAddColumn(researchPapers, researchPapers.paperLink);
            }
            if (from < 4) {
              await m.database.customStatement('CREATE INDEX IF NOT EXISTS idx_projects_origin_idea ON projects (origin_idea_id);');
              await m.database.customStatement('CREATE INDEX IF NOT EXISTS idx_research_papers_project ON research_papers (project_id);');
              await m.database.customStatement('CREATE INDEX IF NOT EXISTS idx_job_applications_project ON job_applications (project_id);');
            }
            if (from < 5) {
              await safeAddColumn(projects, projects.deadline);
              await safeAddColumn(projects, projects.repoUrl);
              await safeAddColumn(projects, projects.notes);

              await safeAddColumn(researchPapers, researchPapers.targetVenue);
              await safeAddColumn(researchPapers, researchPapers.submissionDeadline);
              await safeAddColumn(researchPapers, researchPapers.keywords);

              await safeAddColumn(jobApplications, jobApplications.salaryTarget);
              await safeAddColumn(jobApplications, jobApplications.jobUrl);
              await safeAddColumn(jobApplications, jobApplications.contactPerson);
            }
          } catch (e, st) {
            debugPrint('[DB] Migration $from → $to FAILED: $e\n$st');
            rethrow;
          }

          // v6 — Data Retention: recreate project_tasks and research_revisions
          // with nullable FKs (SET NULL) instead of CASCADE DELETE.
          // SQLite does not support ALTER TABLE ... ALTER COLUMN, so we use the
          // recommended rename-create-copy-drop approach inside a transaction.
          if (from < 6) {
            try {
              // Disable FK enforcement during table recreation.
              await m.database.customStatement('PRAGMA foreign_keys = OFF;');

              // --- project_tasks ---
              await m.database.customStatement('DROP TABLE IF EXISTS _project_tasks_old;');
              await m.database.customStatement(
                'ALTER TABLE project_tasks RENAME TO _project_tasks_old;',
              );
              await m.database.customStatement(
                '''
                CREATE TABLE IF NOT EXISTS project_tasks (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  project_id INTEGER REFERENCES projects(id) ON DELETE SET NULL,
                  title TEXT NOT NULL,
                  is_completed INTEGER NOT NULL DEFAULT 0,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
                );
                ''',
              );
              await m.database.customStatement(
                'INSERT OR IGNORE INTO project_tasks SELECT * FROM _project_tasks_old;',
              );
              await m.database.customStatement(
                'DROP TABLE IF EXISTS _project_tasks_old;',
              );

              // --- research_revisions ---
              await m.database.customStatement('DROP TABLE IF EXISTS _research_revisions_old;');
              await m.database.customStatement(
                'ALTER TABLE research_revisions RENAME TO _research_revisions_old;',
              );
              await m.database.customStatement(
                '''
                CREATE TABLE IF NOT EXISTS research_revisions (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  paper_id INTEGER REFERENCES research_papers(id) ON DELETE SET NULL,
                  note TEXT NOT NULL,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
                );
                ''',
              );
              await m.database.customStatement(
                'INSERT OR IGNORE INTO research_revisions SELECT * FROM _research_revisions_old;',
              );
              await m.database.customStatement(
                'DROP TABLE IF EXISTS _research_revisions_old;',
              );

              // Re-enable FK enforcement after recreation.
              await m.database.customStatement('PRAGMA foreign_keys = ON;');
            } catch (e, st) {
              await m.database.customStatement('PRAGMA foreign_keys = ON;');
              debugPrint('[DB] v6 table recreation info: $e\n$st');
              if (!e.toString().toLowerCase().contains('already exists')) {
                rethrow;
              }
            }
          }

          // v7 — Universal Intelligence Search: FTS5 virtual tables.
          if (from < 7) {
            await _setupFtsTables(m);
          }
          if (from < 8) {
            try {
              await m.database.customStatement(
                'ALTER TABLE ideas ADD COLUMN is_sovereign INTEGER NOT NULL DEFAULT 0;',
              );
              debugPrint('[DB] v8 Sovereign Vault column added.');
            } catch (e) {
              if (e.toString().toLowerCase().contains('duplicate column name')) {
                debugPrint('[DB] v8 is_sovereign column already exists, skipping.');
              } else {
                debugPrint('[DB] v8 migration info: $e');
              }
            }
          }
          if (from < 9) {
            await _setupIndices(m);
          }
        },
        beforeOpen: (details) async {
          if (!details.hadUpgrade && details.versionBefore == details.versionNow) {
            // Quick structural check on normal open instead of full integrity_check,
            // avoiding long table-lock stalls on every app launch.
            try {
              final result = await customSelect('PRAGMA quick_check;').getSingle();
              final status = result.data['quick_check'] as String?;
              if (status != null && status != 'ok') {
                debugPrint('[DB] quick_check FAILED: $status — data preserved, flagging for user.');
                // Do NOT delete — only log. A corrupt page is still recoverable
                // via backup. Deletion is done only by the probing logic in
                // openConnection for SQLITE_NOTADB (wrong key / total corruption).
              }
            } catch (e) {
              debugPrint('[DB] quick_check threw: $e');
            }
          }
        },
      );

  // ── Database Indexing ──────────────────────────────────────────────────────

  Future<void> _setupIndices(Migrator m) async {
    try {
      // Ideas table indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ideas_sovereign_created ON ideas (is_sovereign, created_at DESC);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ideas_category ON ideas (category);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ideas_promoted ON ideas (is_promoted);',
      );

      // Projects table indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_projects_status_created ON projects (status, created_at DESC);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_projects_created ON projects (created_at DESC);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_projects_priority ON projects (priority);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_projects_origin_idea ON projects (origin_idea_id);',
      );

      // Project Tasks indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_project_tasks_project_completed ON project_tasks (project_id, is_completed);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_project_tasks_created ON project_tasks (created_at DESC);',
      );

      // Research Papers indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_research_papers_project_status ON research_papers (project_id, status);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_research_papers_updated ON research_papers (updated_at DESC);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_research_papers_created ON research_papers (created_at DESC);',
      );

      // Research Revisions indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_research_revisions_paper ON research_revisions (paper_id, created_at DESC);',
      );

      // Job Applications indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_job_applications_project_status ON job_applications (project_id, status);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_job_applications_created ON job_applications (created_at DESC);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_job_applications_followup ON job_applications (follow_up_date);',
      );

      // Activity Logs indexes
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_activity_logs_timestamp ON activity_logs (timestamp DESC);',
      );
      await m.database.customStatement(
        'CREATE INDEX IF NOT EXISTS idx_activity_logs_category ON activity_logs (category);',
      );

      debugPrint('[DB] High-performance indexes verified.');
    } catch (e, st) {
      debugPrint('[DB] _setupIndices warning: $e\n$st');
    }
  }

  // ── Search helpers ────────────────────────────────────────────────────────

  Future<void> _setupFtsTables(Migrator m) async {
    try {
      // ── Ideas FTS ──────────────────────────────────────────────
      await m.database.customStatement('''
        CREATE VIRTUAL TABLE IF NOT EXISTS fts_ideas
        USING fts5(
          content, category,
          content='ideas', content_rowid='id'
        );
      ''');
      // Populate from existing rows
      await m.database.customStatement(
        'INSERT INTO fts_ideas(fts_ideas) VALUES(\'rebuild\');',
      );
      // Sync triggers
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS ideas_ai AFTER INSERT ON ideas BEGIN
          INSERT INTO fts_ideas(rowid, content, category)
            VALUES (new.id, new.content, new.category);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS ideas_ad AFTER DELETE ON ideas BEGIN
          INSERT INTO fts_ideas(fts_ideas, rowid, content, category)
            VALUES('delete', old.id, old.content, old.category);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS ideas_au AFTER UPDATE ON ideas BEGIN
          INSERT INTO fts_ideas(fts_ideas, rowid, content, category)
            VALUES('delete', old.id, old.content, old.category);
          INSERT INTO fts_ideas(rowid, content, category)
            VALUES (new.id, new.content, new.category);
        END;
      ''');

      // ── Projects FTS ───────────────────────────────────────────
      await m.database.customStatement('''
        CREATE VIRTUAL TABLE IF NOT EXISTS fts_projects
        USING fts5(
          name, description, tech_stack, tags, notes,
          content='projects', content_rowid='id'
        );
      ''');
      await m.database.customStatement(
        'INSERT INTO fts_projects(fts_projects) VALUES(\'rebuild\');',
      );
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS projects_ai AFTER INSERT ON projects BEGIN
          INSERT INTO fts_projects(rowid, name, description, tech_stack, tags, notes)
            VALUES (new.id, new.name, new.description, new.tech_stack, new.tags, new.notes);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS projects_ad AFTER DELETE ON projects BEGIN
          INSERT INTO fts_projects(fts_projects, rowid, name, description, tech_stack, tags, notes)
            VALUES('delete', old.id, old.name, old.description, old.tech_stack, old.tags, old.notes);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS projects_au AFTER UPDATE ON projects BEGIN
          INSERT INTO fts_projects(fts_projects, rowid, name, description, tech_stack, tags, notes)
            VALUES('delete', old.id, old.name, old.description, old.tech_stack, old.tags, old.notes);
          INSERT INTO fts_projects(rowid, name, description, tech_stack, tags, notes)
            VALUES (new.id, new.name, new.description, new.tech_stack, new.tags, new.notes);
        END;
      ''');

      // ── Research Papers FTS ────────────────────────────────────
      await m.database.customStatement('''
        CREATE VIRTUAL TABLE IF NOT EXISTS fts_research_papers
        USING fts5(
          title, abstract_id, keywords, co_authors, target_venue,
          content='research_papers', content_rowid='id'
        );
      ''');
      await m.database.customStatement(
        'INSERT INTO fts_research_papers(fts_research_papers) VALUES(\'rebuild\');',
      );
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS research_papers_ai AFTER INSERT ON research_papers BEGIN
          INSERT INTO fts_research_papers(rowid, title, abstract_id, keywords, co_authors, target_venue)
            VALUES (new.id, new.title, new.abstract_id, new.keywords, new.co_authors, new.target_venue);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS research_papers_ad AFTER DELETE ON research_papers BEGIN
          INSERT INTO fts_research_papers(fts_research_papers, rowid, title, abstract_id, keywords, co_authors, target_venue)
            VALUES('delete', old.id, old.title, old.abstract_id, old.keywords, old.co_authors, old.target_venue);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS research_papers_au AFTER UPDATE ON research_papers BEGIN
          INSERT INTO fts_research_papers(fts_research_papers, rowid, title, abstract_id, keywords, co_authors, target_venue)
            VALUES('delete', old.id, old.title, old.abstract_id, old.keywords, old.co_authors, old.target_venue);
          INSERT INTO fts_research_papers(rowid, title, abstract_id, keywords, co_authors, target_venue)
            VALUES (new.id, new.title, new.abstract_id, new.keywords, new.co_authors, new.target_venue);
        END;
      ''');

      // ── Job Applications FTS ───────────────────────────────────
      await m.database.customStatement('''
        CREATE VIRTUAL TABLE IF NOT EXISTS fts_job_applications
        USING fts5(
          company, role, jd_snapshot, cover_letter, contact_person,
          content='job_applications', content_rowid='id'
        );
      ''');
      await m.database.customStatement(
        'INSERT INTO fts_job_applications(fts_job_applications) VALUES(\'rebuild\');',
      );
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS job_applications_ai AFTER INSERT ON job_applications BEGIN
          INSERT INTO fts_job_applications(rowid, company, role, jd_snapshot, cover_letter, contact_person)
            VALUES (new.id, new.company, new.role, new.jd_snapshot, new.cover_letter, new.contact_person);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS job_applications_ad AFTER DELETE ON job_applications BEGIN
          INSERT INTO fts_job_applications(fts_job_applications, rowid, company, role, jd_snapshot, cover_letter, contact_person)
            VALUES('delete', old.id, old.company, old.role, old.jd_snapshot, old.cover_letter, old.contact_person);
        END;
      ''');
      await m.database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS job_applications_au AFTER UPDATE ON job_applications BEGIN
          INSERT INTO fts_job_applications(fts_job_applications, rowid, company, role, jd_snapshot, cover_letter, contact_person)
            VALUES('delete', old.id, old.company, old.role, old.jd_snapshot, old.cover_letter, old.contact_person);
          INSERT INTO fts_job_applications(rowid, company, role, jd_snapshot, cover_letter, contact_person)
            VALUES (new.id, new.company, new.role, new.jd_snapshot, new.cover_letter, new.contact_person);
        END;
      ''');

      debugPrint('[DB] FTS5 tables and triggers created successfully.');
    } catch (e, st) {
      debugPrint('[DB] FTS5 setup info: $e\n$st');
    }
  }

  /// Rebuild all FTS5 indexes from scratch (e.g. after a bulk import).
  /// This is a heavy operation — only call when necessary.
  Future<void> rebuildFtsIndexes() async {
    for (final table in [
      'fts_ideas',
      'fts_projects',
      'fts_research_papers',
      'fts_job_applications',
    ]) {
      try {
        await customStatement("INSERT INTO $table($table) VALUES('rebuild');");
      } catch (e) {
        debugPrint('[DB] rebuildFtsIndexes: $table failed: $e');
      }
    }
  }

  /// Safely flushes the WAL log into the main database file and optimizes query plans.
  /// Should be called before backups, when the app moves to the background,
  /// or before closing background worker connections.
  Future<void> checkpoint() async {
    try {
      await customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
      await customStatement('PRAGMA optimize;');
    } catch (e) {
      debugPrint('[DB] wal_checkpoint failed: $e');
    }
  }
}

QueryExecutor openConnection(String hexKey) {
  ensureSqlCipherInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return LazyDatabase(() async {
    ensureSqlCipherInitialized();
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File('${dbFolder.path}${Platform.pathSeparator}velvet.db');

    void applyKeyAndValidate(dynamic rawDb) {
      rawDb.execute("PRAGMA key = \"x'$hexKey'\";");
      // Set busy_timeout (10s) so concurrent isolate/thread access waits gracefully
      // instead of instantly failing with SqliteException(5): database is locked.
      rawDb.execute('PRAGMA busy_timeout = 10000;');
      rawDb.execute('PRAGMA journal_mode = WAL;');
      rawDb.execute('PRAGMA synchronous = NORMAL;');
      // Cap WAL file growth: checkpoint every 1000 pages (~4 MB) automatically.
      rawDb.execute('PRAGMA wal_autocheckpoint = 1000;');
      // Memory-mapped I/O — 128 MB window for high-speed sequential & random reads.
      rawDb.execute('PRAGMA mmap_size = 134217728;');
      // Dedicated 32 MB page cache for high-speed in-memory lookups (-32768 KiB = 32 MB).
      rawDb.execute('PRAGMA cache_size = -32768;');
      rawDb.execute('PRAGMA temp_store = MEMORY;');
      // Utilize up to 4 worker threads for auxiliary tasks like sorting and index scans.
      rawDb.execute('PRAGMA threads = 4;');
      rawDb.execute('PRAGMA foreign_keys = ON;');
      // Validate the key is correct — throws SQLITE_NOTADB (26) if wrong/corrupt.
      rawDb.select('PRAGMA user_version;');
    }

    // If a db file exists, probe it first so we catch corruption/key mismatch early.
    if (file.existsSync()) {
      NativeDatabase? probe;
      bool quarantineAndReset = false;
      try {
        probe = NativeDatabase(file, setup: applyKeyAndValidate);
        final executor = await probe.ensureOpen(_ProbeUser());
        if (executor) {
          debugPrint('[DB] Key verified successfully via probe.');
        }
      } on SqliteException catch (e) {
        // SQLITE_NOTADB (26) or SQLITE_AUTH (23) means the file cannot be decrypted
        // with the current key — quarantine it safely without deleting user data.
        const sqliteAuth = 23;
        const sqliteNotADb = 26;
        if (e.resultCode == sqliteNotADb || e.resultCode == sqliteAuth) {
          debugPrint('[DB] openConnection: SqliteException(${e.resultCode}) detected. Quarantining unreadable database.');
          quarantineAndReset = true;
        } else {
          debugPrint('[DB] openConnection: non-fatal SqliteException during probe ($e). Keeping file.');
        }
      } catch (e) {
        // Non-sqlite errors during probe (I/O, etc.) — log but keep the file.
        debugPrint('[DB] openConnection: probe exception ($e). Keeping file.');
      } finally {
        // Always close the probe connection before moving/restoring files.
        try {
          await probe?.close();
        } catch (_) {}
      }

      if (quarantineAndReset) {
        final ts = DateTime.now().millisecondsSinceEpoch;
        // Move broken db + wal/shm sidecars to quarantine (never delete).
        for (final suffix in ['', '-wal', '-shm']) {
          final f = File('${file.path}$suffix');
          if (f.existsSync()) {
            final qPath = '${file.path}$suffix.quarantine_$ts';
            try {
              f.renameSync(qPath);
            } catch (_) {
              try {
                f.copySync(qPath);
              } catch (_) {}
            }
          }
        }

        // Attempt zero-loss auto-restore from the newest verified authentic backup.
        try {
          final backupDir = Directory('${dbFolder.path}${Platform.pathSeparator}backups');
          if (backupDir.existsSync()) {
            final files = backupDir.listSync().whereType<File>().where((f) => f.path.endsWith('.db')).toList();
            files.sort((a, b) {
              try {
                return b.lastModifiedSync().compareTo(a.lastModifiedSync());
              } catch (_) {
                return b.path.compareTo(a.path);
              }
            });
            for (final candidate in files) {
              if (await verifyDatabaseFile(candidate, hexKey)) {
                debugPrint('[DB] Auto-recovering workspace from verified backup: ${candidate.path}');
                candidate.copySync(file.path);
                break;
              }
            }
          }
        } catch (restoreErr) {
          debugPrint('[DB] Auto-restore attempt warning: $restoreErr');
        }
      }
    }

    return NativeDatabase(file, setup: applyKeyAndValidate);
  });
}

class _ProbeUser extends QueryExecutorUser {
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}

  @override
  int get schemaVersion => 1;
}

/// Verifies if a given database file can be decrypted and opened with [hexKey].
/// Returns true if valid, false if wrong key, corrupted, or cannot be decrypted.
Future<bool> verifyDatabaseFile(File file, String hexKey) async {
  ensureSqlCipherInitialized();
  final cleanKey = hexKey.trim();
  // SQLCipher 256-bit AES keys must be strictly 64 hexadecimal characters.
  if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
    return false;
  }
  // A valid SQLite/SQLCipher database has a minimum page size of 512 bytes.
  if (!file.existsSync() || file.lengthSync() < 512) return false;
  NativeDatabase? probe;
  try {
    probe = NativeDatabase(file, setup: (rawDb) {
      rawDb.execute("PRAGMA key = \"x'$cleanKey'\";");
      // Force page decryption & schema verification: throws SQLITE_NOTADB (26) on bad key/file
      rawDb.select('SELECT count(*) FROM sqlite_master;');
    });
    return await probe.ensureOpen(_ProbeUser());
  } catch (_) {
    return false;
  } finally {
    try {
      await probe?.close();
    } catch (_) {}
  }
}


/// Provides the active [VelvetDatabase] instance.
///
/// Returns null when the vault is locked (key not yet decrypted). Consumers
/// should watch this provider and show the lock screen rather than crashing.
/// The provider rebuilds automatically when [decryptedDbKeyProvider] changes.
final databaseProvider = Provider<VelvetDatabase?>((ref) {
  final hexKey = ref.watch(decryptedDbKeyProvider);

  // Key is null when the vault is locked (app just launched, biometrics
  // not yet provided, or explicit lock called). Return null instead of
  // throwing — UI layers guard on null and show the lock screen.
  if (hexKey == null || hexKey.isEmpty) {
    return null;
  }

  final conn = openConnection(hexKey);
  final db = VelvetDatabase(conn);

  ref.onDispose(() async {
    await db.close();
  });

  return db;
});

/// Non-nullable convenience provider for consumers that are only mounted
/// **after** the vault is unlocked (all feature screens, repositories, etc.).
///
/// Throws a descriptive [StateError] if accessed while locked, which surfaces
/// as an [ErrorWidget] rather than silently corrupting state.
/// The root app guards navigation so that feature routes are never reachable
/// while locked, making the assertion here a genuine programming error.
final requiredDatabaseProvider = Provider<VelvetDatabase>((ref) {
  final db = ref.watch(databaseProvider);
  if (db == null) {
    throw StateError(
      'requiredDatabaseProvider accessed while vault is locked. '
      'Ensure this provider is only used behind the authenticated route guard.',
    );
  }
  return db;
});
