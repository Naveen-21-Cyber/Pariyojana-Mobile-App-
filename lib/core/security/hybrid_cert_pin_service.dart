// Hybrid Quantum-Ready Certificate Pin Service
//
// Stores the SPKI SHA-256 pin hashes for both the classical and
// Quantum-ready (beta) hybrid certificates that are bundled in
// `android/app/src/main/res/raw/`.
//
// These pins are used by the Kotlin-side HybridCertPinner for startup
// validation and can optionally be applied to any Dart-layer HTTP client
// (e.g., Dio's SecurityContext or a custom badCertificateCallback).
//
// ── Key facts ──────────────────────────────────────────────────────────
//   Upload signing keystore fingerprint (SHA-256):
//     8D:AD:0D:04:A5:0B:26:D1:B6:DD:E6:FC:CB:DE:C1:C4:
//     A2:52:DF:06:36:18:9A:D4:57:53:B1:95:A4:57:E5:50
//
//   Classical cert SPKI pin (SHA-256, base64):
//     luGNNUGx1bagWszV1VD/wtGdWnAvu0sx1ik5a3iVFzE=
//     Subject : CN=Android, OU=Android, O=Google Inc.
//     Expires : 2056-08-26
//
//   PQC hybrid cert SPKI pin (SHA-256, base64):
//     YfaClAPzfgRtCu3M9v3uMNt5GkEAD7o+zMYWUd3v070=
//     Expires : 2056-08-26
// ───────────────────────────────────────────────────────────────────────

/// SPKI SHA-256 pin (base64) for the bundled classical hybrid certificate.
///
/// File: `res/raw/hybrid_classical_cert.der`
/// Subject: CN=Android, OU=Android, O=Google Inc., L=Mountain View
const String kClassicalCertSpkiPin =
    'luGNNUGx1bagWszV1VD/wtGdWnAvu0sx1ik5a3iVFzE=';

/// SPKI SHA-256 pin (base64) for the bundled Quantum-ready (beta) PQC cert.
///
/// File: `res/raw/hybrid_pqc_cert.der`
/// Beta status: extended validation performed by HybridCertPinner.kt at runtime.
const String kPqcCertSpkiPin =
    'YfaClAPzfgRtCu3M9v3uMNt5GkEAD7o+zMYWUd3v070=';

/// The SHA-256 signing certificate fingerprint (colon-separated hex) of
/// `android/app/upload-keystore.jks` used by FreeRASP / TalSec's `signingCertHashes`.
///
/// Converted to base64: ja0NBKULJtG23eb8y97BxKJS3wY2GJrUV1OxlaRX5VA=
const String kAppSigningCertSha256Hex =
    '8D:AD:0D:04:A5:0B:26:D1:B6:DD:E6:FC:CB:DE:C1:C4:'
    'A2:52:DF:06:36:18:9A:D4:57:53:B1:95:A4:57:E5:50';

/// Base64-encoded version of [kAppSigningCertSha256Hex] (upload keystore).
/// Used directly in `TalsecConfig.signingCertHashes`.
const String kAppSigningCertBase64 =
    'ja0NBKULJtG23eb8y97BxKJS3wY2GJrUV1OxlaRX5VA=';

/// Google Play App Signing certificate fingerprint (from Play Console):
/// SHA-256: 2B:4B:CB:10:89:29:FD:A3:CA:46:19:9E:DE:E7:AB:77:9A:60:33:A7:D5:53:A7:9C:8B:B0:4E:26:E0:7C:8A:91
/// SHA-1:   80:B0:21:4E:DB:74:C5:E1:FB:32:8B:88:C0:53:04:4B:DB:58:2A:36
/// Base64:  K0vLEIkp/aPKRhme3uerd5pgM6fVU6eci7BOJuB8ipE=
const String kPlayAppSigningCertSha256Hex =
    '2B:4B:CB:10:89:29:FD:A3:CA:46:19:9E:DE:E7:AB:77:'
    '9A:60:33:A7:D5:53:A7:9C:8B:B0:4E:26:E0:7C:8A:91';

/// Google Play App Signing certificate hash in Base64 (used directly in FreeRASP).
const String kPlayAppSigningCertBase64 =
    'K0vLEIkp/aPKRhme3uerd5pgM6fVU6eci7BOJuB8ipE=';

/// All active SPKI pins as a list — useful for HTTP client pin-set construction.
const List<String> kAllCertSpkiPins = [
  kClassicalCertSpkiPin,
  kPqcCertSpkiPin,
];
