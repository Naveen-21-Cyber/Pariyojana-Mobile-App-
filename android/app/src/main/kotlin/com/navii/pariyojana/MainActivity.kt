package com.navii.pariyojana

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.media.MediaDrm
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Base64
import android.view.WindowManager
import androidx.activity.enableEdgeToEdge
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterFragmentActivity(), FlutterUiDisplayListener {
    private val CHANNEL = "com.navii.velvet/icon"
    private val PLAY_CHANNEL = "velvet/play_inline_install"
    private val SYSTEM_CHANNEL = "com.navii.pariyojana/system"

    private val pendingDisableComponents = mutableListOf<String>()
    private var isFlagSecureActive = false

    private val flagSecureReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val enable = intent?.getBooleanExtra("enable", true) ?: true
            setFlagSecure(enable)
        }
    }

    private fun setFlagSecure(enable: Boolean) {
        try {
            if (enable) {
                window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
            isFlagSecureActive = enable
        } catch (e: Exception) { /* Ignored */ }
    }

    // Play In-App Update
    private val appUpdateManager by lazy { AppUpdateManagerFactory.create(this) }
    private var playMethodChannel: MethodChannel? = null
    private val installStateListener = InstallStateUpdatedListener { state ->
        val channel = playMethodChannel ?: return@InstallStateUpdatedListener
        when (state.installStatus()) {
            InstallStatus.DOWNLOADING -> {
                val total = state.totalBytesToDownload()
                val downloaded = state.bytesDownloaded()
                val progress = if (total > 0) ((downloaded * 100) / total).toInt() else 0
                channel.invokeMethod("onUpdateDownloading", progress)
            }
            InstallStatus.DOWNLOADED -> channel.invokeMethod("onUpdateDownloaded", null)
            InstallStatus.INSTALLING -> channel.invokeMethod("onUpdateInstalling", null)
            InstallStatus.FAILED -> channel.invokeMethod("onUpdateFailed", "Install failed")
            else -> {}
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        // Phase 2: Register 3 dynamic shortcuts (long-press home screen icon)
        // Streak day count is read from SharedPreferences — no PII exposed.
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.N_MR1) {
            try {
                val prefs     = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                val streakKey = "flutter.streak_current_days"
                val streakDay = prefs.getInt(streakKey, 0)
                DynamicShortcutsManager.register(this, streakDay)
            } catch (e: Exception) {
                android.util.Log.w("MainActivity", "DynamicShortcuts: ${e.message}")
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── Hybrid Cert Pin Validation (SPKI SHA-256) ────────────────────────
        // Validates both bundled DER certs (classical + PQC) against known pins.
        // In release builds, any breach terminates the process immediately.
        HybridCertPinner.validate(applicationContext) { breachReason ->
            android.util.Log.e("HybridCertPinner", "CERT BREACH: $breachReason")
            if (!BuildConfig.DEBUG) {
                android.os.Process.killProcess(android.os.Process.myPid())
            }
        }

        // ── Hypervisor / Emulator Bypass Detection ────────────────────────────
        // Checks Android Build fields for QEMU, Genymotion, BlueStacks, AVD,
        // and WSA fingerprints. Stage 1 of 2 (Stage 2: FreeRASP onSimulator).
        // Release builds running in any hypervisor-backed environment are killed.
        HybridCertPinner.detectHypervisor { hypervisorInfo ->
            android.util.Log.e("HybridCertPinner", "HYPERVISOR BREACH: $hypervisorInfo")
            if (!BuildConfig.DEBUG) {
                android.os.Process.killProcess(android.os.Process.myPid())
            }
        }

        // Apply high refresh rate immediately at engine init (before first frame)
        applyHighRefreshRate()

        // FLAG_SECURE is applied in onFlutterUiDisplayed() — AFTER Flutter paints
        // its first black frame — to prevent the OEM gray window flash on RealmeOS
        // and other ColorOS-derivative ROMs that render FLAG_SECURE windows gray
        // before the first frame is composited.
        // Register listener so onFlutterUiDisplayed() fires when first frame is ready.
        flutterEngine.renderer.addIsDisplayingFlutterUiListener(this)

        // Only register runtime receiver in DEBUG mode to prevent any third-party app from toggling FLAG_SECURE
        if (BuildConfig.DEBUG) {
            try {
                val filter = IntentFilter("com.navii.pariyojana.TOGGLE_FLAG_SECURE")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    registerReceiver(flagSecureReceiver, filter, Context.RECEIVER_EXPORTED)
                } else {
                    registerReceiver(flagSecureReceiver, filter)
                }
            } catch (e: Exception) { /* Ignored */ }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "changeIcon" -> {
                    val iconName = call.argument<String>("iconName") ?: "pariyojanaDefault"
                    try {
                        val pm = applicationContext.packageManager
                        val pkg = applicationContext.packageName

                        val aliasMap = mapOf(
                            "pariyojanaDefault" to "$pkg.MainActivity",
                            "sketchPen" to "$pkg.MainActivityPen",
                            "redJournal" to "$pkg.MainActivityJournal",
                            "paperCurl" to "$pkg.MainActivityCurl",
                            "gingerCat" to "$pkg.MainActivityCat",
                            "notesPouch" to "$pkg.MainActivityNotes",
                            "cosmicOrb" to "$pkg.MainActivityCosmic",
                            "twilightCat" to "$pkg.MainActivityTwilight",
                            "gtaVibe" to "$pkg.MainActivityGta",
                            "blinkyCompanion" to "$pkg.MainActivityBlinky"
                        )

                        val targetComponent = aliasMap[iconName] ?: "$pkg.MainActivity"

                        // 1. Immediately enable the chosen target component
                        pm.setComponentEnabledSetting(
                            ComponentName(pkg, targetComponent),
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                            PackageManager.DONT_KILL_APP
                        )

                        // 2. Queue inactive components to disable onStop to prevent Android AMS
                        // from killing the active foreground task immediately!
                        synchronized(pendingDisableComponents) {
                            pendingDisableComponents.clear()
                            for ((_, comp) in aliasMap) {
                                if (comp != targetComponent) {
                                    pendingDisableComponents.add(comp)
                                }
                            }
                        }
                        // 3. Re-register dynamic shortcuts for the new active launcher icon
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N_MR1) {
                            try {
                                val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                                val streakDay = prefs.getInt("flutter.streak_current_days", 0)
                                DynamicShortcutsManager.register(this, streakDay)
                            } catch (_: Exception) {}
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ICON_ERROR", e.localizedMessage, null)
                    }
                }
                "openBatterySettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (ex: Exception) {
                            result.error("BATTERY_ERROR", ex.localizedMessage, null)
                        }
                    }
                }
                "getHardwareDrmFingerprint" -> {
                    try {
                        val WIDEVINE_UUID = UUID(-0x121074568629b532L, -0x5c37d823277d3f13L)
                        val mediaDrm = MediaDrm(WIDEVINE_UUID)
                        val deviceIdBytes = mediaDrm.getPropertyByteArray(MediaDrm.PROPERTY_DEVICE_UNIQUE_ID)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            mediaDrm.close()
                        } else {
                            @Suppress("DEPRECATION")
                            mediaDrm.release()
                        }
                        result.success(Base64.encodeToString(deviceIdBytes, Base64.NO_WRAP))
                    } catch (e: Exception) {
                        val fallbackId = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                        result.success("DRM_HW_FALLBACK_$fallbackId")
                    }
                }
                "toggleFlagSecure" -> {
                    try {
                        val enable = call.argument<Boolean>("enable") ?: true
                        setFlagSecure(enable)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("FLAG_ERROR", e.localizedMessage, null)
                    }
                }
                "isFlagSecureEnabled" -> {
                    result.success(isFlagSecureActive)
                }
                else -> result.notImplemented()
            }
        }

        // ── Play In-App Updates channel ──────────────────────────────────────
        val playChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, PLAY_CHANNEL
        )
        playMethodChannel = playChannel
        appUpdateManager.registerListener(installStateListener)

        playChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkForUpdate" -> {
                    appUpdateManager.appUpdateInfo.addOnSuccessListener { info ->
                        when (info.updateAvailability()) {
                            UpdateAvailability.UPDATE_AVAILABLE -> result.success("available")
                            UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS -> result.success("available")
                            else -> result.success("upToDate")
                        }
                    }.addOnFailureListener { e ->
                        result.error("CHECK_FAILED", e.localizedMessage, null)
                    }
                }
                "startFlexibleUpdate" -> {
                    appUpdateManager.appUpdateInfo.addOnSuccessListener { info ->
                        try {
                            appUpdateManager.startUpdateFlow(
                                info, this,
                                AppUpdateOptions.defaultOptions(AppUpdateType.FLEXIBLE)
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("START_FAILED", e.localizedMessage, null)
                        }
                    }.addOnFailureListener { e ->
                        result.error("INFO_FAILED", e.localizedMessage, null)
                    }
                }
                "startImmediateUpdate" -> {
                    appUpdateManager.appUpdateInfo.addOnSuccessListener { info ->
                        try {
                            appUpdateManager.startUpdateFlow(
                                info, this,
                                AppUpdateOptions.defaultOptions(AppUpdateType.IMMEDIATE)
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("START_FAILED", e.localizedMessage, null)
                        }
                    }.addOnFailureListener { e ->
                        result.error("INFO_FAILED", e.localizedMessage, null)
                    }
                }
                "completeUpdate" -> {
                    appUpdateManager.completeUpdate()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // ── System Integration channel (Quick Settings Tile & Dynamic Shortcuts) ──
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYSTEM_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestAddQuickCaptureTile" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        try {
                            val statusBarManager = getSystemService(StatusBarManager::class.java)
                            val componentName = ComponentName(this, PariyojanaQuickCaptureTile::class.java)
                            val icon = Icon.createWithResource(this, R.mipmap.ic_launcher)
                            statusBarManager.requestAddTileService(
                                componentName,
                                "Quick Capture",
                                icon,
                                mainExecutor
                            ) { statusCode ->
                                // Callback result
                            }
                            result.success("requested")
                        } catch (e: Exception) {
                            result.error("TILE_REQUEST_FAILED", e.localizedMessage, null)
                        }
                    } else {
                        result.success("manual_only")
                    }
                }
                "syncShortcuts" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N_MR1) {
                        try {
                            val streakDays = call.argument<Int>("streakDays") ?: 0
                            DynamicShortcutsManager.register(this, streakDays)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHORTCUTS_FAILED", e.localizedMessage, null)
                        }
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // ── Native Idea Reminder TTS Alarm Channel ──────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.navii.pariyojana/tts_alarm").setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleTtsReminder" -> {
                    val ideaId = (call.argument<Number>("ideaId"))?.toInt() ?: 0
                    val title = call.argument<String>("title").orEmpty()
                    val body = call.argument<String>("body").orEmpty()
                    val triggerAtMillis = (call.argument<Number>("triggerAtMillis"))?.toLong()
                        ?: (System.currentTimeMillis() + 60_000L)
                    val isRecurring = call.argument<Boolean>("isRecurring") ?: false
                    val hour = (call.argument<Number>("hour"))?.toInt() ?: 9
                    val minute = (call.argument<Number>("minute"))?.toInt() ?: 0
                    IdeaTtsReminderReceiver.schedule(
                        context = applicationContext,
                        ideaId = ideaId,
                        title = title,
                        body = body,
                        triggerAtMillis = triggerAtMillis,
                        isRecurring = isRecurring,
                        hour = hour,
                        minute = minute,
                    )
                    result.success(true)
                }
                "cancelTtsReminder" -> {
                    val ideaId = (call.argument<Number>("ideaId"))?.toInt() ?: 0
                    IdeaTtsReminderReceiver.cancel(applicationContext, ideaId)
                    result.success(true)
                }
                "speakNow" -> {
                    val text = call.argument<String>("text").orEmpty().take(320)
                    if (text.isNotBlank()) {
                        IdeaTtsReminderReceiver.speakAsync(applicationContext, text)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // ── Nothing Phone Glyph channel ──────────────────────────────────────
        // MUST pass `this` (Activity context) — the Glyph SDK's bindService call
        // requires an Activity/Service context. applicationContext causes
        // onServiceConnected to never fire on some Nothing Phone firmware builds.
        GlyphChannel.register(this, flutterEngine)
    }

    override fun onFlutterUiDisplayed() {
        // Called by FlutterUiDisplayListener once the first Flutter frame is painted.
        // Safe to apply FLAG_SECURE here — the black/cream background is already on screen,
        // so RealmeOS / ColorOS cannot flash a gray native window surface.
        setFlagSecure(true)
    }

    override fun onFlutterUiNoLongerDisplayed() {
        // No action needed — FLAG_SECURE stays active while app is foregrounded
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        applyHighRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        applyHighRefreshRate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N_MR1) {
            try {
                val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                val streakDay = prefs.getInt("flutter.streak_current_days", 0)
                DynamicShortcutsManager.register(this, streakDay)
            } catch (_: Exception) {}
        }
    }

    override fun onStop() {
        super.onStop()
        // When leaving foreground (user goes home or switches apps), disable older aliases safely!
        try {
            val pm = applicationContext.packageManager
            val pkg = applicationContext.packageName
            synchronized(pendingDisableComponents) {
                for (comp in pendingDisableComponents) {
                    pm.setComponentEnabledSetting(
                        ComponentName(pkg, comp),
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                        PackageManager.DONT_KILL_APP
                    )
                }
                pendingDisableComponents.clear()
            }
        } catch (e: Exception) { /* Ignored */ }
    }

    override fun onDestroy() {
        super.onDestroy()
        try { flutterEngine?.renderer?.removeIsDisplayingFlutterUiListener(this) } catch (e: Exception) { /* Ignored */ }
        try { appUpdateManager.unregisterListener(installStateListener) } catch (e: Exception) { /* Ignored */ }
        try { unregisterReceiver(flagSecureReceiver) } catch (e: Exception) { /* Ignored */ }
        GlyphChannel.cleanup()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        // Re-apply on every focus gain (e.g. after returning from Settings or camera)
        if (hasFocus) applyHighRefreshRate()
    }

    /**
     * Applies the highest possible display refresh rate.
     *
     * Strategy:
     * 1. preferredDisplayModeId → panel's maximum supported mode (90Hz, 120Hz, 144Hz, 165Hz, etc.)
     * 2. Android 11+ (API 30+) preferredMinDisplayRefreshRate = maxMode.refreshRate → locks minimum Hz to max panel rate
     * 3. Android 11+ (API 30+) preferredMaxDisplayRefreshRate = maxMode.refreshRate → allows full max Hz
     * 4. preferredRefreshRate = maxMode.refreshRate → backward compatibility for Android 6-10
     *
     * These settings together prevent Android's SurfaceFlinger and thermal governor
     * from throttling down to 60Hz while the app is in the foreground.
     */
    private fun applyHighRefreshRate() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                // Modern API 30+ (Android 11 - 15+): Use display and preferredDisplayModeId
                display?.supportedModes?.maxByOrNull { it.refreshRate }?.let { maxMode ->
                    val layoutParams = window.attributes
                    layoutParams.preferredDisplayModeId = maxMode.modeId
                    try {
                        layoutParams.javaClass.getField("preferredMinDisplayRefreshRate").setFloat(layoutParams, maxMode.refreshRate)
                        layoutParams.javaClass.getField("preferredMaxDisplayRefreshRate").setFloat(layoutParams, maxMode.refreshRate)
                    } catch (e: Exception) { /* Field not present on this SDK/ROM */ }
                    window.attributes = layoutParams
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                // Legacy Android 6 - 10 (API 23 - 29) backward compatibility fallback
                @Suppress("DEPRECATION")
                val display = windowManager.defaultDisplay
                display?.supportedModes?.maxByOrNull { it.refreshRate }?.let { maxMode ->
                    val layoutParams = window.attributes
                    layoutParams.preferredDisplayModeId = maxMode.modeId
                    @Suppress("DEPRECATION")
                    layoutParams.preferredRefreshRate = maxMode.refreshRate
                    window.attributes = layoutParams
                }
            }
        } catch (e: Exception) {
            // Ignore — device may not support high refresh rate selection
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.hasExtra("disable_flag_secure")) {
            val disable = intent.getBooleanExtra("disable_flag_secure", false)
            setFlagSecure(!disable)
        }
    }


}
