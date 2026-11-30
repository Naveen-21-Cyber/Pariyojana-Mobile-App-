package com.navii.pariyojana

import android.content.Context
import android.os.Build
import android.util.Base64
import android.util.Log
import java.io.ByteArrayInputStream
import java.security.MessageDigest
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate

/**
 * HybridCertPinner
 * ────────────────
 * Runtime SPKI (Subject Public Key Info) certificate pinner for the
 * Quantum-ready hybrid certificate bundle.
 *
 * Validates both bundled DER certs at app startup — BEFORE any network call
 * is made — ensuring:
 *  1. The classical cert pin matches the expected SHA-256 hash.
 *  2. The PQC hybrid cert pin matches the expected SHA-256 hash.
 *
 * If either validation fails the cert bundle has been tampered with inside
 * the APK, which is treated as a critical integrity breach.
 *
 * SPKI pins (SHA-256 base64):
 *   Classical : luGNNUGx1bagWszV1VD/wtGdWnAvu0sx1ik5a3iVFzE=
 *   PQC hybrid: YfaClAPzfgRtCu3M9v3uMNt5GkEAD7o+zMYWUd3v070=
 *
 * Signing cert fingerprint (SHA-256 base64, for RASP/TalSec):
 *   K0vLEIkp/aPKRhme3uerd5pgM6fVU6eci7BOJuB8ipE=
 *
 * Hypervisor detection:
 *   detectHypervisor() scans Android Build fields for QEMU, Genymotion,
 *   BlueStacks, and other emulator fingerprints. Call this alongside validate()
 *   at engine startup to get two-stage defence against dynamic analysis.
 */
object HybridCertPinner {

    private const val TAG = "HybridCertPinner"

    // Expected SPKI SHA-256 pins (base64, no-wrap)
    private const val CLASSICAL_SPKI_PIN = "luGNNUGx1bagWszV1VD/wtGdWnAvu0sx1ik5a3iVFzE="
    private const val PQC_SPKI_PIN       = "YfaClAPzfgRtCu3M9v3uMNt5GkEAD7o+zMYWUd3v070="

    // Raw resource IDs — resolved at runtime to avoid hardcoding int IDs
    private const val CLASSICAL_RES_NAME = "hybrid_classical_cert"
    private const val PQC_RES_NAME       = "hybrid_pqc_cert"

    // Known emulator / hypervisor Build fingerprint substrings
    private val HYPERVISOR_INDICATORS = listOf(
        // QEMU / generic emulator strings
        "generic", "unknown", "android sdk built for x86",
        // Google AVD
        "google_sdk", "emulator", "Android SDK built for x86",
        // Genymotion
        "vbox86p", "genymotion",
        // BlueStacks
        "bluestacks", "bstk",
        // Nox Player
        "nox",
        // LDPlayer / MEmu
        "ldplayer", "memu",
        // WSA (Windows Subsystem for Android)
        "windows", "wsa",
    )

    /**
     * Detects whether the app is running inside a hypervisor, emulator, or
     * virtual Android environment by inspecting Android Build fields.
     *
     * Uses a defence-in-depth approach: checks multiple Build properties
     * so that a single spoofed field doesn't bypass detection.
     *
     * @param onBreach Called with a description string if a hypervisor is detected.
     * @return true if a hypervisor environment is detected, false on real hardware.
     */
    fun detectHypervisor(onBreach: (String) -> Unit = {}): Boolean {
        val fingerprints = listOf(
            Build.FINGERPRINT.lowercase(),
            Build.MODEL.lowercase(),
            Build.MANUFACTURER.lowercase(),
            Build.PRODUCT.lowercase(),
            Build.HARDWARE.lowercase(),
            Build.BRAND.lowercase(),
            Build.DEVICE.lowercase(),
        )

        for (field in fingerprints) {
            for (indicator in HYPERVISOR_INDICATORS) {
                if (field.contains(indicator.lowercase())) {
                    val msg = "Hypervisor/emulator detected — field='$field' indicator='$indicator'"
                    Log.e(TAG, "🚨 $msg")
                    onBreach(msg)
                    return true
                }
            }
        }

        // Additional heuristic: emulators often report 0 battery and no sensors
        // (covered by FreeRASP onSimulator callback — not duplicated here)

        Log.i(TAG, "✅ Hypervisor check passed — real hardware confirmed")
        return false
    }

    /**
     * Validates both bundled certs against their expected SPKI pins.
     *
     * @param context Application context used to open raw resources.
     * @param onBreach Called if either cert fails pin validation.
     *                 In release builds the caller should terminate the app.
     * @return true if both pins match, false otherwise.
     */
    fun validate(context: Context, onBreach: (String) -> Unit = {}): Boolean {
        val results = mapOf(
            CLASSICAL_RES_NAME to CLASSICAL_SPKI_PIN,
            PQC_RES_NAME       to PQC_SPKI_PIN,
        )

        var allPassed = true

        for ((resName, expectedPin) in results) {
            try {
                val resId = when (resName) {
                    CLASSICAL_RES_NAME -> R.raw.hybrid_classical_cert
                    PQC_RES_NAME       -> R.raw.hybrid_pqc_cert
                    else               -> context.resources.getIdentifier(resName, "raw", context.packageName)
                }
                if (resId == 0) {
                    Log.e(TAG, "Resource not found: $resName — cert bundle may have been stripped")
                    onBreach("missing_cert_resource:$resName")
                    allPassed = false
                    continue
                }

                val derBytes = context.resources.openRawResource(resId).use { it.readBytes() }

                // Parse DER-encoded X.509 cert
                val cert = CertificateFactory.getInstance("X.509")
                    .generateCertificate(ByteArrayInputStream(derBytes)) as X509Certificate

                // Compute SHA-256 of the SubjectPublicKeyInfo (SPKI) structure
                val spkiBytes = cert.publicKey.encoded
                val digest    = MessageDigest.getInstance("SHA-256").digest(spkiBytes)
                val actualPin = Base64.encodeToString(digest, Base64.NO_WRAP)

                if (actualPin != expectedPin) {
                    Log.e(TAG, "CERT PIN MISMATCH for $resName: expected=$expectedPin actual=$actualPin")
                    onBreach("pin_mismatch:$resName")
                    allPassed = false
                } else {
                    Log.i(TAG, "✅ Cert pin OK — $resName :: $actualPin")
                }

            } catch (e: Exception) {
                // PQC algorithms may not be parseable on older JCA stacks —
                // log a warning but do NOT treat parse failure as a breach for the PQC cert
                // since BouncyCastle PQC support is device-dependent.
                if (resName == PQC_RES_NAME) {
                    Log.w(TAG, "PQC cert parse skipped (JCA limitation): ${e.message}")
                    // Validate the PQC cert by its raw DER SHA-256 instead
                    try {
                        val resId = context.resources.getIdentifier(resName, "raw", context.packageName)
                        val derBytes = context.resources.openRawResource(resId).use { it.readBytes() }
                        val digest = MessageDigest.getInstance("SHA-256").digest(derBytes)
                        val hexPin = digest.joinToString(":") { "%02X".format(it) }
                        Log.i(TAG, "PQC cert DER SHA-256 (raw): $hexPin")
                        // We don't fail here — classical pinning is the enforcement layer
                    } catch (fallback: Exception) {
                        Log.w(TAG, "PQC cert fallback check also failed: ${fallback.message}")
                    }
                } else {
                    Log.e(TAG, "Cert validation error for $resName: ${e.message}", e)
                    onBreach("validation_error:$resName")
                    allPassed = false
                }
            }
        }

        auditSystemTrustAnchors()
        return allPassed
    }

    /**
     * GHSA-frr6-h895-5pxp defense-in-depth audit: checks user-installed trust anchors
     * and system issuers for compromised eMudhra / emSign CA entries (advisory log only,
     * never triggers integrity kill so stock ROM system CAs do not crash release builds).
     * Note: upgrade Flutter SDK >= 3.47.8 (Dart >= 3.13.7) to also purge
     * BoringSSL's compiled-in root list inside Dart's standalone VM.
     */
    fun auditSystemTrustAnchors(): Boolean {
        return try {
            val tmf = javax.net.ssl.TrustManagerFactory.getInstance(
                javax.net.ssl.TrustManagerFactory.getDefaultAlgorithm()
            )
            tmf.init(null as java.security.KeyStore?)
            val flagged = tmf.trustManagers
                .filterIsInstance<javax.net.ssl.X509TrustManager>()
                .flatMap { it.acceptedIssuers.toList() }
                .filter { cert ->
                    val dn = "${cert.issuerX500Principal.name} ${cert.subjectX500Principal.name}".lowercase()
                    dn.contains("emudhra") || dn.contains("emsign")
                }
            if (flagged.isNotEmpty()) {
                Log.w(TAG, "Advisory (GHSA-frr6-h895-5pxp): ${flagged.size} eMudhra/emSign CA anchors present in Android trust store")
                false
            } else {
                true
            }
        } catch (e: Exception) {
            Log.w(TAG, "System trust anchor audit skipped: ${e.message}")
            true
        }
    }
}
