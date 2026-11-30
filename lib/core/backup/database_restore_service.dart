import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logger/logger.dart';
import '../database/database.dart';
import '../background/background_service.dart';
import '../security/secure_storage_service.dart';
import '../security/security_sanitizer.dart';

/// Metadata for a verified database backup file found during auto-discovery.
class BackupCandidateInfo {
  final File file;
  final String displayName;
  final String source;
  final DateTime modifiedTime;
  final int sizeBytes;

  const BackupCandidateInfo({
    required this.file,
    required this.displayName,
    required this.source,
    required this.modifiedTime,
    required this.sizeBytes,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Result of an automated zero-intervention database restore.
class AutoRestoreResult {
  final bool success;
  final String message;
  final BackupCandidateInfo? candidate;

  const AutoRestoreResult({
    required this.success,
    required this.message,
    this.candidate,
  });
}

class DatabaseRestoreService {
  static final _logger = Logger();

  /// Scans known app storage locations, tests cryptographic compatibility against
  /// [hexKey], and returns all authentic, uncorrupted Velvet backups found.
  /// No user file selection is required.
  static Future<List<BackupCandidateInfo>> scanAndFindValidBackups(String hexKey) async {
    final validBackups = <BackupCandidateInfo>[];
    final cleanKey = hexKey.trim();
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
      _logger.w('scanAndFindValidBackups: Invalid hex key provided.');
      return validBackups;
    }
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final searchDirs = <Directory>[
        Directory('${docDir.path}${Platform.pathSeparator}backups'),
        Directory('${docDir.path}${Platform.pathSeparator}backups${Platform.pathSeparator}cloud_simulated'),
        docDir,
      ];

      final candidateFiles = <File>[];
      final seenPaths = <String>{};

      for (final dir in searchDirs) {
        if (!await dir.exists()) continue;
        try {
          final entities = await dir.list().toList();
          for (final entity in entities) {
            if (entity is! File) continue;
            final path = entity.path;
            final filename = entity.uri.pathSegments.last;

            // Must be a .db file and must NOT be the active live database
            if (!path.endsWith('.db') || filename == 'velvet.db') continue;
            // Exclude temporary pre-restore rollback snapshots unless necessary
            if (filename.startsWith('temp_') || filename.contains('.pre_restore_backup')) continue;

            if (seenPaths.add(path)) {
              candidateFiles.add(entity);
            }
          }
        } catch (e) {
          _logger.w('Error scanning directory ${dir.path}: $e');
        }
      }

      // Sort newest candidates first
      candidateFiles.sort((a, b) {
        try {
          return b.lastModifiedSync().compareTo(a.lastModifiedSync());
        } catch (_) {
          return b.path.compareTo(a.path);
        }
      });

      // Cryptographically verify each candidate against active hexKey
      for (final candidate in candidateFiles) {
        try {
          final isValid = await verifyDatabaseFile(candidate, hexKey);
          if (isValid) {
            final stat = candidate.statSync();
            final filename = candidate.uri.pathSegments.last;
            final isCloudSimulated = candidate.path.contains('cloud_simulated');

            validBackups.add(BackupCandidateInfo(
              file: candidate,
              displayName: filename,
              source: isCloudSimulated ? 'Cloud Cache Snapshot' : 'Encrypted Local Snapshot',
              modifiedTime: stat.modified,
              sizeBytes: stat.size,
            ));
          } else {
            _logger.w('Skipping invalid/incompatible candidate: ${candidate.path}');
          }
        } catch (e) {
          _logger.w('Failed verification on ${candidate.path}: $e');
        }
      }
    } catch (e) {
      _logger.e('Failed to scan for valid backups: $e');
    }

    return validBackups;
  }

  /// Automatically locates the newest verified authentic local backup.
  static Future<BackupCandidateInfo?> findLatestVerifiedLocalBackup(String hexKey) async {
    final validBackups = await scanAndFindValidBackups(hexKey);
    return validBackups.isNotEmpty ? validBackups.first : null;
  }

  /// Performs a completely automated zero-intervention database restore.
  /// The app scans, identifies the latest authentic verified backup matching [hexKey],
  /// and restores it cleanly over `velvet.db`.
  static Future<AutoRestoreResult> autoRestoreLatestBackup({
    required String hexKey,
    VelvetDatabase? currentDb,
  }) async {
    final cleanKey = hexKey.trim();
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
      return const AutoRestoreResult(
        success: false,
        message: 'Invalid encryption key format. Expected 64-hex characters.',
      );
    }
    try {
      final candidate = await findLatestVerifiedLocalBackup(cleanKey);
      if (candidate == null) {
        return const AutoRestoreResult(
          success: false,
          message: 'No valid encrypted backups matching your security key were found on this device.',
        );
      }

      final success = await restoreDatabase(
        backupFile: candidate.file,
        hexKey: hexKey,
        currentDb: currentDb,
      );

      if (success) {
        return AutoRestoreResult(
          success: true,
          message: 'Successfully restored workspace from ${candidate.displayName} (${candidate.formattedSize})',
          candidate: candidate,
        );
      } else {
        return const AutoRestoreResult(
          success: false,
          message: 'Database restore operation encountered an error during verification.',
        );
      }
    } catch (e) {
      _logger.e('Auto-restore failed: $e');
      return AutoRestoreResult(
        success: false,
        message: 'Restore failed: $e',
      );
    }
  }

  /// Prompts the user to pick a SQLite / SQLCipher backup file from local storage (advanced fallback).
  static Future<File?> pickDatabaseFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        dialogTitle: 'Select Velvet Database Backup (.db)',
      );

      if (result != null && result.files.single.path != null) {
        final safePath = SecuritySanitizer.sanitizeFilePath(result.files.single.path!);
        if (safePath.isEmpty) return null;
        final pickedFile = File(safePath);
        if (await pickedFile.exists()) {
          return pickedFile;
        }
      }
    } catch (e) {
      _logger.e('Failed to pick database file: $e');
    }
    return null;
  }

  /// Lists all local backup snapshots found in the app documents backups directory.
  static Future<List<File>> getLocalBackups() async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${docDir.path}${Platform.pathSeparator}backups');
      if (!await backupDir.exists()) return [];

      final files = await backupDir.list().toList();
      final backupFiles = files
          .whereType<File>()
          .where((f) => f.path.endsWith('.db') && f.path.contains('velvet_backup_'))
          .toList();

      backupFiles.sort((a, b) {
        try {
          return b.lastModifiedSync().compareTo(a.lastModifiedSync());
        } catch (_) {
          return b.path.compareTo(a.path);
        }
      });

      return backupFiles;
    } catch (e) {
      _logger.e('Failed to get local backups: $e');
      return [];
    }
  }

  /// Creates an on-demand manual local backup immediately.
  static Future<File?> createManualLocalBackup({VelvetDatabase? db}) async {
    try {
      if (db != null) {
        await db.checkpoint();
      }

      final secureStorage = SecureStorageService();
      await BackgroundService.performDatabaseBackup(secureStorage, db: db);

      final backups = await getLocalBackups();
      return backups.isNotEmpty ? backups.first : null;
    } catch (e) {
      _logger.e('Manual local backup failed: $e');
      return null;
    }
  }

  /// Restores a verified backup file over the active `velvet.db`.
  ///
  /// Steps:
  /// 1. Cryptographically verifies that [backupFile] can be decrypted with [hexKey].
  /// 2. Flushes and checkpoints [currentDb] if running.
  /// 3. Backs up the active `velvet.db` to a `.pre_restore_backup` safety snapshot.
  /// 4. Closes active db handle.
  /// 5. Overwrites `velvet.db` with [backupFile].
  /// 6. Deletes any lingering `velvet.db-wal` and `velvet.db-shm` journal files.
  /// 7. Verifies the newly placed `velvet.db`.
  static Future<bool> restoreDatabase({
    required File backupFile,
    required String hexKey,
    VelvetDatabase? currentDb,
    Directory? targetDocDir,
  }) async {
    final cleanKey = hexKey.trim();
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
      _logger.e('Restore aborted: Invalid hex key format.');
      return false;
    }
    try {
      if (!await backupFile.exists()) {
        _logger.e('Restore aborted: Backup file does not exist at ${backupFile.path}');
        return false;
      }

      // 1. Verify key before touching anything
      final isValidKey = await verifyDatabaseFile(backupFile, cleanKey);
      if (!isValidKey) {
        _logger.e('Restore aborted: Backup file cannot be decrypted with current key.');
        throw StateError('The selected backup file cannot be decrypted with your active security key.');
      }

      Directory docDir;
      if (targetDocDir != null) {
        docDir = targetDocDir;
      } else {
        try {
          docDir = await getApplicationDocumentsDirectory();
        } catch (_) {
          docDir = backupFile.parent;
        }
      }
      final liveDb = File('${docDir.path}${Platform.pathSeparator}velvet.db');
      final walFile = File('${docDir.path}${Platform.pathSeparator}velvet.db-wal');
      final shmFile = File('${docDir.path}${Platform.pathSeparator}velvet.db-shm');

      // 2. Checkpoint & close active DB
      if (currentDb != null) {
        try {
          await currentDb.checkpoint();
          await currentDb.close();
        } catch (e) {
          debugPrint('[DB Restore] checkpoint/close warning: $e');
        }
      }

      // 3. Create rollback safety copy of current live db
      if (await liveDb.exists()) {
        try {
          final safetyCopy = File('${docDir.path}${Platform.pathSeparator}velvet_pre_restore_${DateTime.now().millisecondsSinceEpoch}.db');
          await liveDb.copy(safetyCopy.path);
        } catch (e) {
          debugPrint('[DB Restore] safety copy warning: $e');
        }
      }

      // 4. Copy candidate backup over velvet.db
      await backupFile.copy(liveDb.path);

      // 5. Delete old WAL & SHM files to prevent stale log replaying
      if (await walFile.exists()) {
        try {
          await walFile.delete();
        } catch (_) {}
      }
      if (await shmFile.exists()) {
        try {
          await shmFile.delete();
        } catch (_) {}
      }

      // 6. Verify restored file
      final verified = await verifyDatabaseFile(liveDb, hexKey);
      if (!verified) {
        _logger.e('Restore verification check failed on newly placed database!');
        return false;
      }

      _logger.i('Database successfully restored from ${backupFile.path}!');
      return true;
    } catch (e) {
      _logger.e('restoreDatabase error: $e');
      rethrow;
    }
  }
}
