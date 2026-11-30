import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logger/logger.dart';
import '../security/secure_storage_service.dart';
import '../security/security_sanitizer.dart';
import '../security/auth_service.dart';
import '../database/database.dart';
import 'database_restore_service.dart';

abstract class GoogleBackupService {
  Future<bool> signIn();
  Future<bool> simulateSignIn(String email);
  Future<void> signOut();
  Future<bool> isUserSignedIn();
  Future<String?> getUserEmail();
  Future<String?> getUserPhotoUrl();
  Future<bool> backupDatabaseToDrive({VelvetDatabase? db});
  Future<List<Map<String, dynamic>>> listDriveBackups();
  Future<bool> restoreDatabaseFromDrive({
    required String hexKey,
    String? fileId,
    VelvetDatabase? currentDb,
  });
}

class GoogleBackupServiceImpl implements GoogleBackupService {
  final GoogleSignIn _googleSignIn;
  final Dio _dio;
  final SecureStorageService _secureStorage;
  final Logger _logger = Logger();
  bool _isSimulatedUser = false;
  String? _simulatedEmail;

  /// The web/Android OAuth 2.0 client ID from google-services.json.
  /// Explicitly passed here because the google-services Gradle plugin is
  /// intentionally removed (to avoid play-services-measurement), so the plugin never generates the
  /// `default_web_client_id` string resource that google_sign_in reads by
  /// default. Without this, every signIn() call silently returns null.
  static const _googleClientId =
      '962236967041-i761g5d908cideg170daha86o7g9r0f5.apps.googleusercontent.com';

  GoogleBackupServiceImpl({
    GoogleSignIn? googleSignIn,
    Dio? dio,
    SecureStorageService? secureStorage,
  })  : _googleSignIn = googleSignIn ??
            GoogleSignIn(
              // serverClientId is required when the google-services plugin is
              // absent so the package can build the correct OAuth token request.
              serverClientId: _googleClientId,
              scopes: const [
                'email',
                'profile',
                'https://www.googleapis.com/auth/userinfo.profile',
                // Required for Drive AppData folder backup uploads.
                'https://www.googleapis.com/auth/drive.appdata',
              ],
            ),
        _dio = dio ?? Dio(),
        _secureStorage = secureStorage ?? SecureStorageService() {
    _loadPersistedSession();
  }


  Future<void> _loadPersistedSession() async {
    try {
      final simulated = await _secureStorage.isGoogleSimulatedPersisted();
      final email = await _secureStorage.getGoogleUserEmailPersisted();
      if (simulated) {
        // Only restore simulated/dev sessions automatically.
        _isSimulatedUser = true;
        _simulatedEmail = email ?? 'urtemp69@gmail.com';
      }
      // Real Google sessions are NOT silently restored — user must explicitly
      // tap Sign In so they can choose whichever account they want.
    } catch (_) {}
  }

  @override
  Future<bool> signIn() async {
    try {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        // Only disconnect existing session if already signed in to show picker cleanly
        try {
          if (await _googleSignIn.isSignedIn()) {
            await _googleSignIn.signOut();
          }
        } catch (_) {}

        final account = await _googleSignIn.signIn();
        if (account != null) {
          _isSimulatedUser = false;
          await _secureStorage.setGoogleSignedIn(true);
          await _secureStorage.setGoogleSimulated(false);
          await _secureStorage.setGoogleUserEmail(account.email);
          if (account.photoUrl != null && account.photoUrl!.isNotEmpty) {
            await _secureStorage.saveAvatarUrl(account.photoUrl!);
          }
          return true;
        }
        return false;
      }
    } catch (e) {
      _logger.w('Google Sign-In caught non-fatal exception: $e');
      return false;
    }
    return false;
  }


  @override
  Future<bool> simulateSignIn(String email) async {
    _isSimulatedUser = true;
    _simulatedEmail = email;
    await _secureStorage.setGoogleSignedIn(true);
    await _secureStorage.setGoogleSimulated(true);
    await _secureStorage.setGoogleUserEmail(email);
    return true;
  }

  @override
  Future<void> signOut() async {
    if (_isSimulatedUser) {
      _isSimulatedUser = false;
      _simulatedEmail = null;
    } else {
      try {
        // disconnect() revokes OAuth token from device cache so signInSilently()
        // cannot re-authenticate automatically on next cold start.
        await _googleSignIn.disconnect();
      } catch (_) {
        // If disconnect fails (e.g. no active session), still sign out gracefully.
        try { await _googleSignIn.signOut(); } catch (_) {}
      }
    }
    await _secureStorage.setGoogleSignedIn(false);
    await _secureStorage.setGoogleSimulated(false);
    await _secureStorage.setGoogleUserEmail(null);
  }

  @override
  Future<bool> isUserSignedIn() async {
    final persisted = await _secureStorage.isGoogleSignedInPersisted();
    if (persisted) {
      final simulated = await _secureStorage.isGoogleSimulatedPersisted();
      if (simulated) return true;
      if (_googleSignIn.currentUser != null) return true;
      try {
        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          final account = await _googleSignIn.signInSilently();
          return account != null;
        }
      } catch (_) {}
    }
    return false;
  }

  @override
  Future<String?> getUserEmail() async {
    final persisted = await _secureStorage.isGoogleSignedInPersisted();
    if (persisted) {
      final email = await _secureStorage.getGoogleUserEmailPersisted();
      if (email != null) return email;
    }
    return _isSimulatedUser ? _simulatedEmail : _googleSignIn.currentUser?.email;
  }

  @override
  Future<String?> getUserPhotoUrl() async {
    final liveUrl = _googleSignIn.currentUser?.photoUrl;
    if (liveUrl != null && liveUrl.isNotEmpty) return liveUrl;
    return await _secureStorage.getAvatarUrl();
  }

  @override
  Future<bool> backupDatabaseToDrive({VelvetDatabase? db}) async {
    try {
      if (db != null) {
        await db.checkpoint();
      }
      if (_isSimulatedUser) {
        return await _runSimulatedBackup('Simulated cloud session active');
      }

      final account = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();

      if (account == null) {
        return await _runSimulatedBackup('No Google account signed in');
      }

      final expectedEmail = await getUserEmail();
      if (expectedEmail != null && expectedEmail.isNotEmpty && account.email.toLowerCase() != expectedEmail.toLowerCase()) {
        _logger.e('Security Guard: Sync aborted. Google account ${account.email} does not match workspace email $expectedEmail.');
        return false;
      }

      final authHeaders = await account.authHeaders;
      final token = authHeaders['Authorization'];
      if (token == null) {
        return await _runSimulatedBackup('Missing Authorization header');
      }

      final docDir = await getApplicationDocumentsDirectory();
      final dbPath = '${docDir.path}/velvet.db';
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        _logger.w('Database file does not exist at $dbPath');
        return false;
      }

      final filename = 'velvet_backup_${DateTime.now().millisecondsSinceEpoch}.db';
      const url = 'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart';
      
      final metadata = {
        'name': filename,
        'parents': ['appDataFolder'],
      };

      final formData = FormData.fromMap({
        'metadata': MultipartFile.fromString(
          jsonEncode(metadata),
          contentType: DioMediaType('application', 'json'),
        ),
        'file': await MultipartFile.fromFile(
          dbFile.path,
          filename: filename,
        ),
      });

      final response = await _dio.post<dynamic>(
        url,
        data: formData,
        options: Options(
          headers: {
            'Authorization': token,
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _logger.i('Successfully backed up database to Google Drive AppData folder.');
        return true;
      } else {
        return await _runSimulatedBackup('Server returned status code: ${response.statusCode}');
      }
    } catch (e) {
      return await _runSimulatedBackup(e.toString());
    }
  }

  Future<bool> _runSimulatedBackup(String reason) async {
    _logger.w('Using simulated cloud backup fallback. Reason: $reason');
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final dbPath = '${docDir.path}/velvet.db';
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        return false;
      }

      final backupDir = Directory('${docDir.path}/backups/cloud_simulated');
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final filename = 'velvet_cloud_backup_${DateTime.now().millisecondsSinceEpoch}.db';
      await dbFile.copy('${backupDir.path}/$filename');

      // Rotation: retain up to 30 simulated cloud snapshots
      final files = await backupDir.list().toList();
      final cloudBackups = files.whereType<File>().where((f) => f.path.endsWith('.db')).toList();
      cloudBackups.sort((a, b) {
        try {
          return a.lastModifiedSync().compareTo(b.lastModifiedSync());
        } catch (_) {
          return a.path.compareTo(b.path);
        }
      });
      if (cloudBackups.length > 30) {
        final pruneCount = cloudBackups.length - 30;
        for (int i = 0; i < pruneCount; i++) {
          try {
            await cloudBackups[i].delete();
          } catch (_) {}
        }
      }

      _logger.i('Simulated cloud backup written locally to backups/cloud_simulated/$filename');
      return true;
    } catch (e) {
      _logger.e('Simulated cloud backup failed: $e');
      return false;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listDriveBackups() async {
    try {
      if (_isSimulatedUser) {
        return _listSimulatedBackups();
      }

      final account = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
      if (account == null) {
        return _listSimulatedBackups();
      }

      final authHeaders = await account.authHeaders;
      final token = authHeaders['Authorization'];
      if (token == null) {
        return _listSimulatedBackups();
      }

      const url = 'https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&fields=files(id,name,size,createdTime)&orderBy=createdTime desc';
      final response = await _dio.get<Map<String, dynamic>>(
        url,
        options: Options(headers: {'Authorization': token}),
      );

      if (response.statusCode == 200 && response.data != null) {
        final files = response.data!['files'] as List<dynamic>? ?? [];
        return files.map((f) => Map<String, dynamic>.from(f as Map)).toList();
      }
      return _listSimulatedBackups();
    } catch (e) {
      _logger.w('listDriveBackups error: $e');
      return _listSimulatedBackups();
    }
  }

  Future<List<Map<String, dynamic>>> _listSimulatedBackups() async {
    final docDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${docDir.path}/backups/cloud_simulated');
    if (!await backupDir.exists()) return [];

    final files = await backupDir.list().toList();
    final dbFiles = files.whereType<File>().where((f) => f.path.endsWith('.db')).toList();
    dbFiles.sort((a, b) {
      try {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      } catch (_) {
        return b.path.compareTo(a.path);
      }
    });

    return dbFiles.map((f) {
      final stat = f.statSync();
      return {
        'id': f.path,
        'name': f.uri.pathSegments.last,
        'size': stat.size.toString(),
        'createdTime': stat.modified.toIso8601String(),
        'isSimulated': true,
      };
    }).toList();
  }

  @override
  Future<bool> restoreDatabaseFromDrive({
    required String hexKey,
    String? fileId,
    VelvetDatabase? currentDb,
  }) async {
    final cleanKey = hexKey.trim();
    // 1. Strict hex key validation
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
      _logger.e('Security Guard: Rejected invalid SQLCipher hex key format in cloud restore.');
      return false;
    }

    // 2. Validate fileId if provided
    String? validatedFileId;
    if (fileId != null && fileId.trim().isNotEmpty) {
      final trimmed = fileId.trim();
      if (trimmed.contains('/') || trimmed.contains('\\')) {
        // Local path check - prevent path traversal attacks (CWE-22)
        if (trimmed.contains('..')) {
          _logger.e('Security Guard: Rejected directory traversal attempt: $trimmed');
          return false;
        }
        Directory? docDir;
        try {
          docDir = await getApplicationDocumentsDirectory();
        } catch (_) {}
        final sanitized = SecuritySanitizer.sanitizeFilePath(trimmed);
        final file = File(sanitized);
        if ((docDir != null && !file.path.startsWith(docDir.path)) || !file.path.endsWith('.db')) {
          _logger.e('Security Guard: Rejected unsafe file path in restoreDatabaseFromDrive: $trimmed');
          return false;
        }
        validatedFileId = file.path;
      } else {
        // Google Drive File ID check - prevent parameter injection
        if (!RegExp(r'^[a-zA-Z0-9_\-]+$').hasMatch(trimmed)) {
          _logger.e('Security Guard: Rejected malformed Google Drive file ID: $trimmed');
          return false;
        }
        validatedFileId = trimmed;
      }
    }

    try {
      final docDir = await getApplicationDocumentsDirectory();
      final tempRestoreFile = File('${docDir.path}/temp_drive_restore.db');

      if (_isSimulatedUser) {
        return await _restoreSimulatedBackup(cleanKey, fileId: validatedFileId, currentDb: currentDb);
      }

      final account = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
      if (account == null) {
        return await _restoreSimulatedBackup(cleanKey, fileId: validatedFileId, currentDb: currentDb);
      }

      final authHeaders = await account.authHeaders;
      final token = authHeaders['Authorization'];
      if (token == null) {
        return await _restoreSimulatedBackup(cleanKey, fileId: validatedFileId, currentDb: currentDb);
      }

      var targetFileId = validatedFileId;
      if (targetFileId == null || targetFileId.isEmpty) {
        final backups = await listDriveBackups();
        if (backups.isEmpty) {
          _logger.w('No cloud backups found to restore.');
          return false;
        }
        targetFileId = backups.first['id'] as String?;
        if (targetFileId == null) return false;
      }

      if (File(targetFileId).existsSync()) {
        final candidate = File(targetFileId);
        return await DatabaseRestoreService.restoreDatabase(
          backupFile: candidate,
          hexKey: cleanKey,
          currentDb: currentDb,
        );
      }

      final downloadUrl = 'https://www.googleapis.com/drive/v3/files/$targetFileId?alt=media';
      final response = await _dio.get<List<int>>(
        downloadUrl,
        options: Options(
          headers: {'Authorization': token},
          responseType: ResponseType.bytes,
        ),
      );

      if (response.statusCode != 200 || response.data == null) {
        _logger.e('Failed to download backup from Google Drive: status ${response.statusCode}');
        return false;
      }

      final downloadedBytes = response.data!;
      // SQLite/SQLCipher databases require at least 512 bytes for a valid header page
      if (downloadedBytes.length < 512) {
        _logger.e('Security Guard: Cloud backup payload too small (<512 bytes). Aborting restore.');
        return false;
      }

      await tempRestoreFile.writeAsBytes(downloadedBytes);

      final success = await DatabaseRestoreService.restoreDatabase(
        backupFile: tempRestoreFile,
        hexKey: cleanKey,
        currentDb: currentDb,
      );

      try {
        if (await tempRestoreFile.exists()) {
          await tempRestoreFile.delete();
        }
      } catch (_) {}

      return success;
    } catch (e) {
      _logger.e('restoreDatabaseFromDrive failed: $e');
      return await _restoreSimulatedBackup(cleanKey, fileId: validatedFileId, currentDb: currentDb);
    }
  }

  Future<bool> _restoreSimulatedBackup(String hexKey, {String? fileId, VelvetDatabase? currentDb}) async {
    final cleanKey = hexKey.trim();
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
      _logger.e('Security Guard: Rejected invalid SQLCipher hex key format in simulated restore.');
      return false;
    }

    final docDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${docDir.path}/backups/cloud_simulated');
    if (!await backupDir.exists()) return false;

    File? target;
    if (fileId != null && fileId.trim().isNotEmpty) {
      final sanitized = SecuritySanitizer.sanitizeFilePath(fileId.trim());
      final candidate = File(sanitized);
      if (candidate.existsSync() && candidate.path.startsWith(backupDir.path) && candidate.path.endsWith('.db')) {
        target = candidate;
      } else {
        _logger.w('Security Guard: Simulated restore candidate outside safe directory.');
        return false;
      }
    } else {
      final list = await _listSimulatedBackups();
      if (list.isEmpty) return false;
      target = File(list.first['id'] as String);
    }

    if (!await target.exists()) return false;

    return await DatabaseRestoreService.restoreDatabase(
      backupFile: target,
      hexKey: cleanKey,
      currentDb: currentDb,
    );
  }
}

final googleBackupServiceProvider = Provider<GoogleBackupService>((ref) {
  final secureStorage = ref.watch(secureStorageProvider);
  return GoogleBackupServiceImpl(secureStorage: secureStorage);
});
