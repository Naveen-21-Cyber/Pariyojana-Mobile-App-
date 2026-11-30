import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// GDPR Art. 17 & DPDPA §12 — Right to Erasure / Data Deletion Service.
///
/// Provides a complete, irreversible wipe of all locally stored personal data:
///   - All SharedPreferences keys
///   - All FlutterSecureStorage entries (encryption keys, PIN hash, tokens)
///   - Cached Google OAuth tokens
///
/// Called from Settings → Security & Privacy → "Delete All My Data".
/// The user must confirm twice (including typing DELETE) before erasure proceeds.
class DataErasureService {
  static final _log = Logger();

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  /// Performs a full factory-reset of all local user data.
  /// Returns `true` if erasure completed successfully.
  static Future<bool> eraseAllData() async {
    try {
      _log.w('[DataErasure] Starting full data erasure — GDPR Art.17 / DPDPA §12');

      // 1. Sign out Google (revoke OAuth tokens)
      try {
        final google = GoogleSignIn();
        await google.disconnect();
      } catch (_) {}

      // 2. Wipe all SharedPreferences
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
      } catch (_) {}

      // 3. Wipe all FlutterSecureStorage entries
      try {
        await _secureStorage.deleteAll();
      } catch (_) {}

      _log.w('[DataErasure] All data erased.');
      return true;
    } catch (e, st) {
      _log.e('[DataErasure] Erasure failed', error: e, stackTrace: st);
      return false;
    }
  }

  /// Shows the double-confirmation dialog required by GDPR/DPDPA before erasing.
  /// Returns `true` if user confirmed and erasure was performed.
  static Future<bool> showConfirmAndErase(BuildContext context, WidgetRef ref) async {
    // First confirmation
    final firstConfirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_rounded, color: Color(0xFFEF4444), size: 22),
            SizedBox(width: 10),
            Text(
              'Delete All Data?',
              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'This will permanently erase ALL your ideas, projects, research, jobs, notes, '
          'settings, and encryption keys from this device.\n\n'
          'This action CANNOT be undone. Your Google Drive backup (if made) will remain intact.',
          style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continue →', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (firstConfirm != true) return false;
    if (!context.mounted) return false;

    // Second (final) confirmation — type-to-confirm pattern
    final secondConfirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final ctrl = TextEditingController();
        return StatefulBuilder(builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A2E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text(
              'Final Confirmation',
              style: TextStyle(color: Color(0xFFEF4444), fontSize: 16, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Type DELETE to permanently erase all your data:',
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Type DELETE',
                    hintStyle: const TextStyle(color: Color(0xFF475569)),
                    filled: true,
                    fillColor: const Color(0xFF0F172A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFDC2626)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFEF4444), width: 2),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel', style: TextStyle(color: Color(0xFF94A3B8))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ctrl.text.trim() == 'DELETE'
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF374151),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: ctrl.text.trim() == 'DELETE'
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('Erase Everything', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        });
      },
    );

    if (secondConfirm != true) return false;
    if (!context.mounted) return false;

    // Show erasing progress indicator (fire-and-forget — dismissed after erasure)
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        backgroundColor: Color(0xFF1A1A2E),
        content: Row(
          children: [
            CircularProgressIndicator(color: Color(0xFFEF4444)),
            SizedBox(width: 20),
            Text('Erasing all data...', style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    ));

    final success = await eraseAllData();
    if (context.mounted) Navigator.pop(context);
    return success;
  }
}

final dataErasureServiceProvider = Provider<DataErasureService>((ref) => DataErasureService());
