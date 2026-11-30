# Changelog

All notable changes to Pariyojana are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

---

## [1.3.0] — 2026-11-30 (Build 61)

### Highlights (What's New)
- **Pure OLED Black & Light Theme Polish**: True `#000000` OLED dark surfaces and warm Cream-Peach light surfaces across Vault, PIN Unlock, and Settings.
- **Upgraded 2×2 Android Home Screen Widget**: High-contrast 2×2 layout with instant **+ Capture** button, `22sp` live counters, and immediate `onEnabled()` population.
- **Fresh Settings UI/UX & Command ID Card**: Modernized sentence-case section hierarchy, repositioned Did You Know & Inspired Minds cards, and restored full-gradient Command ID workspace palettes.
- **Reliable Alerts & TTS Idea Reminders**: Added in-app **Exact Alarm Permission** banner inside Notifications & Alerts for punctual scheduled and spoken TTS reminders.
- **Inspired Minds Orbit Upgrade**: Replaced legacy badge codes with clean icon badges (`GO`, `STAR`, `MIND`, `LAB`, `DEV`) and repositioned the orbit section.
- **RealmeOS / ColorOS PIN & Biometric Fix**: Eliminated the gray launch/biometric flash by pinning native launch/normal window backgrounds to `#000000`, restoring warm cream / pure OLED PIN surfaces, and delaying `BiometricPrompt` until route transition settles.

### Security & Play Store Hardening
- **Frame-Synced `FLAG_SECURE`**: Screen privacy shield engages via `FlutterUiDisplayListener.onFlutterUiDisplayed()` right after frame 0 paints — zero gray overlay flash with full screenshot/recents protection.
- **Play Policy Compliance**: Removed `USE_EXACT_ALARM` (retained user-prompted `SCHEDULE_EXACT_ALARM`) and kept `AD_ID`, `REQUEST_INSTALL_PACKAGES`, storage, and location permissions stripped.

---

## [1.2.2] — 2026-11-02 (Build 56)

### Highlights (What's New)
- ⚡ **Instant Cold Launch & Startup**: Streamlined root zone bootstrap pipeline for instantaneous cold starts and fluid screen transitions.
- 🎨 **Silky Touch & Material Ink**: Overhauled Material touch layers across all cards, vaults, and lists for crisp tactile response and zero visual clipping.
- 📱 **Android 13+ Display Shield**: Bounded 3D interactive card geometry and accessibility enhancements optimized for high-refresh screens and custom Android engines.
- 🔒 **Fortified PIN & Biometrics**: Hardened asynchronous lifecycle guards ensuring seamless, interruption-free unlocking.
- 🛡️ **Intelligent Anonymous Diagnostics**: Lightweight, privacy-first technical telemetry keeping Pariyojana rock-solid with zero personal data collection.

### Engineering & Architecture
- **Root Zone Binding Alignment**: Consolidated Flutter bindings initialization and `runApp()` in root zone to eliminate zone mismatch during application startup.
- **Material Touch Wrappers**: Replaced `Container(decoration:)` with dedicated `Material(color:)` wrappers across `clay_card.dart`, `idea_vault_screen.dart`, `settings_screen.dart`, `sovereign_vault_screen.dart`, and `pdf_resume_matcher.dart`.
- **Safe 3D Geometry**: Constrained `Interactive3DTiltCard` with safe height bounds, clamped offset deltas, and identity matrix when idle to prevent non-finite SemanticsNode bounding rect calculations on Realme/Android 13.
- **Frame-Safe Tab Controller**: Deferred tab listener setState callbacks via `addPostFrameCallback` in `WorkspaceTabGuideModal`.
- **Ref Pre-Caching**: Pre-cached Riverpod providers before asynchronous gaps and added `mounted` guards in PIN login and biometric authentication flows.

---

## [1.2.1] — 2026-10-25

### Added
- Streak Emergency Mode: WorkManager periodic check fires escalating alerts at 2h and 30min before midnight when streak is at risk
- Smart Daily Digest: one expandable morning notification summarising streak, pending ideas, stale projects, and job follow-ups
- Quick Settings Tile (`PariyojanaQuickCaptureTile`): add to notification shade for instant idea capture, even from lock screen (Android 7+)
- App Shortcuts (`DynamicShortcutsManager`): long-press home screen icon for 3 shortcuts — New Idea, My Streak, Projects (Android 7.1+)
- Snooze Action: "Remind in 1h" action button on notifications reschedules them via WorkManager one-shot task
- Lockscreen Privacy Mode: all notification content hidden on lock screen until device is unlocked

### Security
- All snooze reschedule payloads are non-sensitive (no PII, no keys stored in WorkManager Data)
- Lockscreen visibility uses Android `NotificationVisibility.private` with sanitized public placeholder

---

## [1.1.1] — 2026-10-20

### Added
- Zero-touch automated database restore from device and Google Drive
- 8MB dedicated SQLite memory cache for lightning-fast querying and smooth scrolling
- Full Public Key Infrastructure (PKI) with RFC 5280 SPKI and PKCS#1 PEM formatting
- SHA-256 constant-time key fingerprinting and tamper verification
- Strict input validation against path traversal (CWE-22) and SQL injection (CWE-89)

### Security
- Total Sovereign Vault isolation: quarantine from interactive knowledge graph
- Cryptographic verification before database restoration
- Automatic cleanup of stale WAL and SHM journal files

---

## [1.0.0] — 2026-08-09

### Added
- Initial public release
- Encrypted vault (AES-256 SQLCipher + PIN/Biometric/Password/TOTP auth)
- Idea Vault with voice, camera, and text capture
- Project Tracker with deadlines and milestones
- Research Tracker with AI summarization
