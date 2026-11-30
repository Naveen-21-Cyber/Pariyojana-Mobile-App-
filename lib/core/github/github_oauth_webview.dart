import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── GitHub OAuth via Chrome Custom Tabs ────────────────────────────────────
//
// flutter_web_auth_2 delegates to Android Chrome Custom Tabs — a real, trusted
// browser context that GitHub accepts. The old WebView approach was rejected by
// GitHub's bot-detection.
//
// Flow:
//   1. Build the GitHub authorize URL with a PKCE-style `state` nonce.
//   2. Call FlutterWebAuth2.authenticate() — opens Chrome Custom Tabs.
//   3. GitHub redirects to pariyojana://oauth/callback?code=...
//   4. CallbackActivity (registered in AndroidManifest.xml) catches the intent
//      and hands the URL back to flutter_web_auth_2.
//   5. Parse and return the `code`.

/// Opens the GitHub OAuth flow via Chrome Custom Tabs and returns the
/// authorization code, or `null` if the user cancels or an error occurs.
///
/// Public API is identical to the previous WebView-based sheet so
/// [GitHubConnectionCard] requires no changes.
class GitHubOAuthSheet {
  GitHubOAuthSheet._();

  static const String _kCallbackScheme = 'pariyojana';

  /// Show the GitHub OAuth flow and return the authorization code.
  ///
  /// Returns `null` if the user cancels, the tab is closed, or an error occurs.
  static Future<String?> show(
    BuildContext context, {
    required String clientId,
    String redirectUri = 'pariyojana://oauth/callback',
    String scope = 'read:user,repo',
  }) async {
    // Generate a random `state` nonce to prevent CSRF.
    final state = _generateState();

    final authUri = Uri(
      scheme: 'https',
      host: 'github.com',
      path: '/login/oauth/authorize',
      queryParameters: {
        'client_id': clientId,
        'scope': scope,
        'redirect_uri': redirectUri,
        'state': state,
      },
    );

    try {
      // Opens Chrome Custom Tabs. Returns the full callback URL, e.g.:
      //   pariyojana://oauth/callback?code=abc123&state=xyz
      final resultUrl = await FlutterWebAuth2.authenticate(
        url: authUri.toString(),
        callbackUrlScheme: _kCallbackScheme,
        options: const FlutterWebAuth2Options(
          intentFlags: ephemeralIntentFlags,
        ),
      );

      final uri = Uri.tryParse(resultUrl);
      if (uri == null) return null;

      // Verify state nonce to guard against CSRF.
      final returnedState = uri.queryParameters['state'];
      if (returnedState != state) {
        debugPrint('[GitHubOAuth] State mismatch — possible CSRF. Aborting.');
        if (context.mounted) {
          _showError(context, 'Security error: OAuth state mismatch. Please try again.');
        }
        return null;
      }

      final code = uri.queryParameters['code'];
      if (code == null || code.isEmpty) {
        final error = uri.queryParameters['error_description'] ?? 'Authorization was denied.';
        if (context.mounted) _showError(context, error);
        return null;
      }

      unawaited(HapticFeedback.lightImpact());
      return code;
    } catch (e) {
      final msg = e.toString();
      // User cancelled (closed Chrome Custom Tab) — not worth surfacing an error.
      final cancelled = msg.contains('CANCELED') ||
          msg.contains('cancel') ||
          msg.contains('user_cancelled') ||
          msg.contains('User cancelled');
      if (!cancelled) {
        debugPrint('[GitHubOAuth] Error: $msg');
        if (context.mounted) {
          _showError(context, 'GitHub sign-in failed. Please try again.');
        }
      }
      return null;
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  static String _generateState() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rng = Random.secure();
    return List.generate(32, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.ubuntu(fontSize: 13),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFCF6679),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
}
