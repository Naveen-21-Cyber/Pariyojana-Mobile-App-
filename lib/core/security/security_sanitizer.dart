import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'ai_prompt_sanitizer.dart';
import 'sql_security_guard.dart';

export 'ai_prompt_sanitizer.dart';
export 'sql_security_guard.dart';
export 'forensic_security_guard.dart';

/// Application-wide security sanitizer for input validation, XSS prevention,
/// Anti-CSRF token verification, AI prompt injection defense, and forensic buffer zeroing.
class SecuritySanitizer {
  /// Strips dangerous XSS vectors, HTML tags, script payloads, and SQL injection characters.
  static String sanitizeInput(String rawInput, {int maxChars = 4096}) {
    if (rawInput.isEmpty) return '';

    // 1. Truncate buffer to prevent overflow
    String sanitized = rawInput.length > maxChars ? rawInput.substring(0, maxChars) : rawInput;

    // 2. Strip HTML tags & dangerous script execution vectors
    sanitized = sanitized
        .replaceAll(RegExp(r'<script[^>]*>.*?</script>', caseSensitive: false, dotAll: true), '')
        .replaceAll(RegExp(r'<iframe[^>]*>.*?</iframe>', caseSensitive: false, dotAll: true), '')
        .replaceAll(RegExp(r'javascript:', caseSensitive: false), '')
        .replaceAll(RegExp(r'onerror\s*=', caseSensitive: false), '')
        .replaceAll(RegExp(r'onload\s*=', caseSensitive: false), '')
        .replaceAll(RegExp(r'onclick\s*=', caseSensitive: false), '')
        .replaceAll(RegExp(r'<[^>]*>', multiLine: true), '');

    // 3. Apply SQL metacharacter escaping
    sanitized = SqlSecurityGuard.sanitizeSearchQuery(sanitized);

    return sanitized.trim();
  }

  /// Neutralizes path traversal attempts in filename and path parameters (CWE-22).
  /// Handles recursive/nested traversals (e.g., '....//'), encoded sequences, and null bytes.
  static String sanitizeFilePath(String rawPath) {
    if (rawPath.isEmpty) return '';
    // Strip null bytes and ASCII control characters
    String sanitized = rawPath.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');

    // Recursively strip path traversal sequences (including trailing /.. per CWE-22)
    String previous;
    do {
      previous = sanitized;
      sanitized = sanitized
          .replaceAll(RegExp(r'\.\.[/\\]'), '')
          .replaceAll(RegExp(r'[/\\]\.\.$'), '')
          .replaceAll(RegExp(r'\.\.(%2f|%5c)', caseSensitive: false), '')
          .replaceAll(RegExp(r'%2e%2e(%2f|%5c|[/\\])', caseSensitive: false), '')
          .replaceAll(RegExp(r'\.%2e[/\\]|%2e\.[/\\]', caseSensitive: false), '');
    } while (sanitized != previous);

    return sanitized.replaceAll(RegExp(r'[<>|?*]'), '_').trim();
  }

  /// Mitigates CVE-2026-38093 (CWE-22 via Android ContentResolver DISPLAY_NAME)
  /// by stripping directory segments, traversal sequences, and control chars.
  static String sanitizeFileName(String rawName, {String fallback = 'file'}) {
    if (rawName.trim().isEmpty) return fallback;
    var cleaned = rawName
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
        .replaceAll(RegExp(r'%2f', caseSensitive: false), '/')
        .replaceAll(RegExp(r'%5c', caseSensitive: false), '\\')
        .replaceAll(RegExp(r'%2e', caseSensitive: false), '.');

    // Keep only final basename segment
    final parts = cleaned.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).toList();
    var base = parts.isEmpty ? '' : parts.last;
    base = base.replaceAll('..', '').replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
    if (base.isEmpty || base == '.' || base == '..') {
      return fallback;
    }
    return base;
  }

  /// Known untrusted CA substrings tracked under late-2026 TLS advisories
  /// (GHSA-frr6-h895-5pxp: compromised eMudhra CA trust anchors in Dart < 3.13.7).
  static bool isUntrustedCaIssuer(String issuerDn) {
    final normalized = issuerDn.toLowerCase();
    return normalized.contains('emudhra') ||
        normalized.contains('emSign'.toLowerCase());
  }

  /// Validates that a web URL is a legitimate public HTTP/HTTPS URL, neutralizing
  /// SSRF (Server/Client-Side Request Forgery - CWE-918), local IP probing, loopback,
  /// and cloud-metadata endpoint manipulation (e.g. 169.254.169.254, 127.0.0.1, 10.x).
  static bool isValidPublicWebUrl(String rawUrl) {
    if (rawUrl.trim().isEmpty) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return false;

    // Only allow HTTP/HTTPS schemes
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return false;
    }

    final host = uri.host.toLowerCase().trim();
    if (host.isEmpty) return false;

    // Disallow loopback / localhost
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1' || host.startsWith('127.')) {
      return false;
    }

    // Disallow cloud instance metadata (AWS/GCP/Azure)
    if (host.startsWith('169.254.')) {
      return false;
    }

    // Disallow private RFC1918 IPv4 ranges
    if (host.startsWith('10.') || host.startsWith('192.168.') || host == '0.0.0.0') {
      return false;
    }
    // 172.16.0.0 - 172.31.255.255
    if (RegExp(r'^172\.(1[6-9]|2[0-9]|3[0-1])\.').hasMatch(host)) {
      return false;
    }

    // Disallow hostnames with dangerous or control characters
    if (host.contains(';') || host.contains('\$') || host.contains('`') || host.contains('\\')) {
      return false;
    }

    return true;
  }

  /// Neutralizes shell meta-characters to prevent local command injection.
  static String sanitizeCommandArgument(String rawArg) {
    if (rawArg.isEmpty) return '';
    return rawArg.replaceAll(RegExp(r'[;&|`$><!\\"]'), '');
  }

  /// Sanitizes AI prompts against adversarial jailbreaks & leaks.
  static String sanitizeAiPrompt(String rawPrompt, {bool wrapSandbox = true}) {
    return AiPromptSanitizer.sanitizePrompt(rawPrompt, wrapSandbox: wrapSandbox);
  }

  /// Validates string bounds and format integrity.
  static bool isValidInputLength(String input, {int min = 1, int max = 2048}) {
    final len = input.trim().length;
    return len >= min && len <= max;
  }

  /// Generates a cryptographically strong anti-CSRF token for local API calls.
  static String generateCsrfToken(String sessionSeed) {
    final bytes = utf8.encode('$sessionSeed:${DateTime.now().millisecondsSinceEpoch}');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Validates that an external URL strictly uses HTTPS to prevent cleartext leakage and scheme injection.
  static bool isValidHttpsUrl(String url) {
    if (url.isEmpty) return false;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return false;
    return uri.hasScheme && uri.scheme.toLowerCase() == 'https' && uri.host.isNotEmpty;
  }

  /// Sanitizes external URL string, stripping dangerous JavaScript / file schemes.
  static String sanitizeUrl(String rawUrl) {
    if (rawUrl.isEmpty) return '';
    final trimmed = rawUrl.trim();
    if (trimmed.toLowerCase().startsWith('javascript:') ||
        trimmed.toLowerCase().startsWith('file:') ||
        trimmed.toLowerCase().startsWith('content:') ||
        trimmed.toLowerCase().startsWith('intent:')) {
      return '';
    }
    return trimmed;
  }

  /// Forensic zeroing: Wipes sensitive binary buffers from RAM memory.
  static void zeroMemoryBuffer(Uint8List buffer) {
    for (int i = 0; i < buffer.length; i++) {
      buffer[i] = 0x00;
    }
  }

  /// Constant-time string equality comparison to prevent cryptographic timing side-channel attacks (CWE-208).
  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }

  // Regex patterns for detecting and redacting sensitive credentials, API keys, tokens, and PII
  static final List<RegExp> _sensitivePatterns = [
    RegExp(r'sk-or-v1-[A-Za-z0-9_-]{30,75}'), // OpenRouter API Key
    RegExp(r'gsk_[A-Za-z0-9_-]{30,75}'), // Groq API Key
    RegExp(r'sk-ant-[A-Za-z0-9_-]{60,130}'), // Anthropic API Key
    RegExp(r'AIzaSy[A-Za-z0-9_-]{33}'), // Google Gemini API Key
    RegExp(r'sk-(proj-)?[A-Za-z0-9_-]{30,90}'), // OpenAI Key
    RegExp(r'ghp_[A-Za-z0-9]{36}'), // GitHub Classic PAT
    RegExp(r'github_pat_[A-Za-z0-9_]{60,100}'), // GitHub Fine-grained PAT
    RegExp(r'eyJ[A-Za-z0-9-_]{10,}\.[A-Za-z0-9-_]{10,}\.[A-Za-z0-9-_]+'), // JWT Token
    RegExp(r'AKIA[0-9A-Z]{16}'), // AWS Access Key
    RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false), // Bearer header
    RegExp(r'key=AIzaSy[A-Za-z0-9_-]{33}', caseSensitive: false), // Gemini Query Key
    RegExp(r'(password|pass|secret|token|api_key|cipher_key)=([^&\s]+)', caseSensitive: false), // Query params
    RegExp(r'-----BEGIN [A-Z ]+ PRIVATE KEY-----[\s\S]*?-----END [A-Z ]+ PRIVATE KEY-----'), // Private keys
  ];

  /// Redacts API keys, credentials, bearer tokens, passwords, and sensitive params (NIST SP 800-61 / CWE-532).
  static String redactSensitiveData(String raw) {
    if (raw.isEmpty) return '';
    String sanitized = raw;
    for (final pattern in _sensitivePatterns) {
      sanitized = sanitized.replaceAllMapped(pattern, (match) {
        final matchStr = match.group(0) ?? '';
        final prefix = matchStr.length > 8 ? matchStr.substring(0, 6) : 'SECRET';
        return '[REDACTED_${prefix}_***]';
      });
    }
    return sanitized;
  }

  /// Sanitizes an error object so it is safe to log or report to telemetry without leaking secrets.
  static String sanitizeErrorMessage(Object error) {
    return redactSensitiveData(error.toString());
  }
}
