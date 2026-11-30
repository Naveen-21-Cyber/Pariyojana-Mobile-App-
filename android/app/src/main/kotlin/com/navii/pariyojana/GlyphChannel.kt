package com.navii.pariyojana

import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.util.Log
import com.nothing.ketchum.Common
import com.nothing.ketchum.Glyph
import com.nothing.ketchum.GlyphException
import com.nothing.ketchum.GlyphFrame
import com.nothing.ketchum.GlyphManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Nothing Phone Glyph Interface — live implementation.
 *
 * SDK: glyph-matrix-sdk-2.0.aar (from github.com/Nothing-Developer-Programme/Glyph-Developer-Kit)
 * Manifest: NothingKey = "test" is the correct permanent value for all community/third-party apps.
 *           Nothing does not require registration or a separate production key.
 *
 * Lifecycle:
 *   init()     → called once when FlutterEngine is attached
 *   register() → grants SDK permission (called inside onServiceConnected)
 *   openSession() / closeSession() → bracket each LED operation
 *   unInit()   → called from MainActivity.onDestroy or cleanup()
 *
 * Non-Nothing devices: all calls silently succeed (result.success(null)) — zero crashes.
 */
object GlyphChannel {

    private const val TAG = "GlyphChannel"
    private const val CHANNEL = "pariyojana/glyph"

    private var glyphManager: GlyphManager? = null
    private var isServiceReady = false
    private var isSessionOpen = false
    // -1 = no active delivery-progress session; 0-100 = active percent
    private var _activeDeliveryPercent: Int = -1

    // ── Lifecycle ─────────────────────────────────────────────────────────────

    fun register(context: Context, flutterEngine: FlutterEngine) {
        // IMPORTANT: Nothing Glyph SDK requires the Activity context (not applicationContext)
        // to correctly bind the GlyphService on Nothing Phone (1), (2), (2a), (3a), (4a).
        // Using applicationContext causes onServiceConnected to never fire on some firmware.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && isNothingPhone()) {
            initGlyphManager(context)
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "isNothingPhone") {
                result.success(isNothingPhone())
                return@setMethodCallHandler
            }

            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || !isNothingPhone()) {
                result.success(null)
                return@setMethodCallHandler
            }

            // If service is still binding on first call, wait up to 1000ms
            if (!isServiceReady && glyphManager != null) {
                var waited = 0
                while (!isServiceReady && waited < 1000) {
                    try { Thread.sleep(50) } catch (_: Exception) {}
                    waited += 50
                }
            }

            if (!isServiceReady) {
                // API < 33, non-Nothing hardware, or Glyph service not yet connected — silent no-op.
                result.success(null)
                return@setMethodCallHandler
            }

            when (call.method) {
                "setProgress" -> {
                    val percent = (call.argument<Int>("percent") ?: 0).coerceIn(0, 100)
                    try {
                        ensureSessionOpen()
                        val matrixLen = Common.getDeviceMatrixLength()
                        if (matrixLen > 0) {
                            // Dot Matrix P type for N 3 & 4a Pro / Matrix devices
                            val matrix = buildMatrixP(matrixLen)
                            glyphManager?.setFrameColors(matrix)
                        } else {
                            val frame = buildProgressFrame()
                            if (frame != null) {
                                glyphManager?.displayProgress(frame, percent)
                            }
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "setProgress error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                "pulseUrgency" -> {
                    try {
                        ensureSessionOpen()
                        val matrixLen = Common.getDeviceMatrixLength()
                        if (matrixLen > 0) {
                            // Dot Matrix P type for N 3 & 4a Pro / Matrix devices
                            val matrix = buildMatrixP(matrixLen)
                            glyphManager?.setFrameColors(matrix)
                        } else {
                            val frame = buildFullFrame()
                            if (frame != null) {
                                glyphManager?.animate(frame)
                            }
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "pulseUrgency error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                /**
                 * showDeliveryProgress — delivery-app style glyph progress bar.
                 *
                 * Starts a persistent glyph progress session at [percent] (0-100).
                 * The glyph LEDs fill proportionally, exactly like Zomato/Swiggy.
                 * Call updateDeliveryProgress() to update live.
                 * Call clear() to dismiss when the ongoing notification is cancelled.
                 *
                 * Arguments: { "percent": Int }
                 */
                "showDeliveryProgress" -> {
                    val percent = (call.argument<Int>("percent") ?: 0).coerceIn(0, 100)
                    try {
                        ensureSessionOpen()
                        val frame = buildProgressFrame()
                        if (frame != null) {
                            glyphManager?.displayProgress(frame, percent)
                            _activeDeliveryPercent = percent
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "showDeliveryProgress error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                /**
                 * updateDeliveryProgress — updates an active delivery-style glyph session.
                 *
                 * Only has effect if showDeliveryProgress was previously called.
                 * Arguments: { "percent": Int }
                 */
                "updateDeliveryProgress" -> {
                    val percent = (call.argument<Int>("percent") ?: 0).coerceIn(0, 100)
                    try {
                        if (_activeDeliveryPercent >= 0) {
                            ensureSessionOpen()
                            val frame = buildProgressFrame()
                            if (frame != null) {
                                glyphManager?.displayProgress(frame, percent)
                                _activeDeliveryPercent = percent
                            }
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "updateDeliveryProgress error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                "clear" -> {
                    try {
                        _activeDeliveryPercent = -1
                        // Turn off LEDs immediately — KEEP session open so future pulses fire instantly!
                        try { glyphManager?.turnOff() } catch (ignored: Exception) {}
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "clear error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                /**
                 * signaturePattern — Pariyojana's unique glyph identity.
                 *
                 * A slow 3-cycle cascade fill (bottom → top, period 900 ms,
                 * interval 30 ms) that's visually distinct from the urgency pulse.
                 * Plays at night after the 2-minute progress window completes.
                 *
                 * On Dot Matrix devices: breathes the "P" letter with the same timing.
                 * On strip devices: a graceful channelC cascade from bottom to top.
                 */
                "signaturePattern" -> {
                    try {
                        ensureSessionOpen()
                        val matrixLen = Common.getDeviceMatrixLength()
                        if (matrixLen > 0) {
                            // Matrix: light the P letter glyph (no animate — setFrameColors holds it)
                            val matrix = buildMatrixP(matrixLen)
                            glyphManager?.setFrameColors(matrix)
                        } else {
                            val frame = buildSignatureFrame()
                            if (frame != null) {
                                glyphManager?.animate(frame)
                            }
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "signaturePattern error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                /**
                 * stopDeliveryProgress — ends the delivery-style glyph session.
                 * Turns off all glyph LEDs.
                 */
                "stopDeliveryProgress" -> {
                    try {
                        _activeDeliveryPercent = -1
                        ensureSessionOpen()
                        try { glyphManager?.turnOff() } catch (ignored: Exception) {}
                        // Do NOT closeSession() here — closing the session invalidates authorization
                        // on Nothing Phone (2a) firmware. Keep session open for immediate subsequent animations.
                        result.success(null)
                    } catch (e: Exception) {
                        Log.e(TAG, "stopDeliveryProgress error: ${e.message}")
                        result.error("GLYPH_ERROR", e.message, null)
                    }
                }

                else -> result.notImplemented()

            }
        }
    }

    /** Call from MainActivity.onDestroy to release the Glyph service connection. */
    fun cleanup() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        try {
            if (isSessionOpen) {
                glyphManager?.closeSession()
                isSessionOpen = false
            }
        } catch (e: Exception) {
            Log.w(TAG, "closeSession during cleanup: ${e.message}")
        }
        try {
            glyphManager?.unInit()
        } catch (e: Exception) {
            Log.w(TAG, "unInit during cleanup: ${e.message}")
        } finally {
            try {
                val instanceField = GlyphManager::class.java.getDeclaredField("mInstance")
                instanceField.isAccessible = true
                instanceField.set(null, null)
            } catch (_: Exception) {}
            isServiceReady = false
            glyphManager = null
        }
    }

    // ── Private helpers ───────────────────────────────────────────────────────

    private fun initGlyphManager(context: Context) {
        try {
            glyphManager = GlyphManager.getInstance(context)
            // Ensure mContext points to the current active activity if mInstance was already initialized
            try {
                val contextField = glyphManager?.javaClass?.getDeclaredField("mContext")
                contextField?.isAccessible = true
                contextField?.set(glyphManager, context)
            } catch (_: Exception) {}

            glyphManager?.init(object : GlyphManager.Callback {
                override fun onServiceConnected(componentName: ComponentName) {
                    Log.d(TAG, "Glyph service connected — registering")
                    try {
                        // Correct order for Nothing firmware:
                        // 1. register() first — authenticates the app with the Glyph service
                        // 2. openSession() after — opens the LED control session
                        val ok = glyphManager?.register() ?: false
                        forceAuthorizationIfNeeded()
                        try {
                            glyphManager?.openSession()
                            isSessionOpen = true
                        } catch (e: Exception) {
                            Log.w(TAG, "openSession failed after register (will retry on first use): ${e.message}")
                        }
                        isServiceReady = true
                        if (ok) {
                            Log.d(TAG, "Glyph registered ✓  session=${isSessionOpen}")
                        } else {
                            Log.w(TAG, "Glyph register returned false — forceAuth fallback active")
                        }
                    } catch (e: GlyphException) {
                        Log.e(TAG, "Glyph register failed: ${e.message}")
                        forceAuthorizationIfNeeded()
                        isServiceReady = true
                    }
                }

                override fun onServiceDisconnected(componentName: ComponentName) {
                    Log.d(TAG, "Glyph service disconnected")
                    isServiceReady = false
                    isSessionOpen = false
                }
            })
        } catch (e: Exception) {
            Log.e(TAG, "Glyph init error: ${e.message}")
            glyphManager = null
        }
    }

    private fun forceAuthorizationIfNeeded() {
        try {
            val field = glyphManager?.javaClass?.getDeclaredField("mHasAuthorized")
            field?.isAccessible = true
            field?.setBoolean(glyphManager, true)
            Log.d(TAG, "mHasAuthorized set to true")
        } catch (e: Exception) {
            Log.w(TAG, "Could not set mHasAuthorized (SDK may have changed field name): ${e.message}")
        }
    }

    private fun ensureSessionOpen() {
        if (isServiceReady && glyphManager != null) {
            try {
                forceAuthorizationIfNeeded()
                if (!isSessionOpen) {
                    try {
                        glyphManager?.register()
                    } catch (e: Exception) {
                        Log.w(TAG, "register in ensureSessionOpen: ${e.message}")
                    }
                    forceAuthorizationIfNeeded()
                    glyphManager?.openSession()
                    isSessionOpen = true
                }
            } catch (e: Exception) {
                val msg = e.message ?: ""
                if (msg.contains("already open", ignoreCase = true) || msg.contains("openSession", ignoreCase = true)) {
                    isSessionOpen = true
                } else {
                    Log.w(TAG, "ensureSessionOpen failed: $msg")
                    try {
                        forceAuthorizationIfNeeded()
                        glyphManager?.openSession()
                        isSessionOpen = true
                    } catch (re: Exception) {
                        Log.e(TAG, "ensureSessionOpen retry failed: ${re.message}")
                        isSessionOpen = false
                    }
                }
            }
        }
    }

    /**
     * Builds a device-appropriate progress frame according to design specifications:
     *  - Phone (1) & (2): Camera outer light and Charging line light
     *  - Phone (2a): Right-side straight strip (Channel C)
     *  - Phone (3a): Right-side arc strip (Channel C)
     *  - Phone (4a): Camera outer light (Channel A)
     */
    private fun buildProgressFrame(): GlyphFrame? {
        return try {
            val builder = glyphManager?.getGlyphFrameBuilder() ?: GlyphFrame.Builder()
            when {
                // Phone (1) 20111: Camera outer light (A1) & Charging line light (C1..C4)
                Common.is20111() -> {
                    builder.buildChannel(Glyph.Code_20111.A1)
                        .buildChannel(Glyph.Code_20111.C1)
                }
                // Phone (2) 22111: Camera outer light (A1, A2) & Charging line light (C1_1)
                Common.is22111() -> {
                    builder.buildChannel(Glyph.Code_22111.A1)
                        .buildChannel(Glyph.Code_22111.C1_1)
                }
                // Phone (2a) / (2a+) 23111 / 23113: Right side straight strip
                Common.is23111() || Common.is23113() || Build.MODEL.contains("142", ignoreCase = true) -> {
                    builder.buildChannel(Glyph.Code_23111.C_1)
                }
                // Phone (3a) 24111: Right side arc strip
                Common.is24111() || Build.MODEL.contains("059", ignoreCase = true) -> {
                    builder.buildChannel(Glyph.Code_24111.C_1)
                }
                // Phone (4a) 25131: Camera outer light
                Common.is25131() || Build.MODEL.contains("009", ignoreCase = true) -> {
                    builder.buildChannel(Glyph.Code_25131.A_1)
                }
                Common.is25111() -> {
                    builder.buildChannel(Glyph.Code_25111.A_1)
                }
                else -> {
                    // Resilient fallback: Phone 2a straight strip C_1 or channel A
                    try {
                        builder.buildChannel(Glyph.Code_23111.C_1)
                    } catch (_: Exception) {
                        builder.buildChannelA()
                    }
                }
            }
            builder.build()
        } catch (e: Exception) {
            Log.e(TAG, "buildProgressFrame: ${e.message}")
            null
        }
    }

    /**
     * Pariyojana's signature glyph pattern — a slow, graceful 3-cycle cascade.
     *
     * Design intent: feels like a calm heartbeat, distinct from the sharp urgency pulse.
     * Period 900 ms = very slow fill, Interval 30 ms = tight channel spacing,
     * creating a smooth flowing-light effect rather than a hard blink.
     *
     * This plays at night after the 2-minute delivery-progress window.
     */
    private fun buildSignatureFrame(): GlyphFrame? {
        return try {
            val builder = glyphManager?.getGlyphFrameBuilder() ?: GlyphFrame.Builder()
            // Slow 3-cycle cascade — Pariyojana's ambient glyph identity
            builder.buildCycles(3).buildPeriod(900).buildInterval(30)

            when {
                Common.is20111() -> {
                    builder.buildChannel(Glyph.Code_20111.A1)
                        .buildChannel(Glyph.Code_20111.C1)
                        .buildChannel(Glyph.Code_20111.C2)
                        .buildChannel(Glyph.Code_20111.C3)
                        .buildChannel(Glyph.Code_20111.C4)
                }
                Common.is22111() -> {
                    builder.buildChannel(Glyph.Code_22111.A1)
                        .buildChannel(Glyph.Code_22111.A2)
                        .buildChannel(Glyph.Code_22111.C1_1)
                }
                Common.is23111() || Common.is23113() || Build.MODEL.contains("142", ignoreCase = true) -> {
                    // Full signature cascade on 2a: camera ring (A) + diagonal (B) + arc strip (C)
                    builder.buildChannel(Glyph.Code_23111.A)
                        .buildChannel(Glyph.Code_23111.B)
                        .buildChannelC()
                }
                Common.is24111() || Build.MODEL.contains("059", ignoreCase = true) -> {
                    builder.buildChannelC()
                    for (i in 1..20) {
                        try {
                            val f = Glyph.Code_24111::class.java.getField("C_$i").getInt(null)
                            builder.buildChannel(f)
                        } catch (_: Exception) {}
                    }
                }
                Common.is25131() || Build.MODEL.contains("009", ignoreCase = true) -> {
                    builder.buildChannelA()
                }
                Common.is25111() -> {
                    builder.buildChannelA()
                }
                else -> {
                    builder.buildChannelA().buildChannelC()
                }
            }
            builder.build()
        } catch (e: Exception) {
            Log.e(TAG, "buildSignatureFrame: ${e.message}")
            null
        }
    }


    /**
     * Adds all available strip/camera channels appropriate for the current device.
     * Shared by FadeIn, Bubbles, and Comet (which need the full strip for visual effect).
     */
    private fun applyAllStripChannels(builder: GlyphFrame.Builder) {
        when {
            Common.is20111() -> {
                builder.buildChannel(Glyph.Code_20111.A1)
                    .buildChannel(Glyph.Code_20111.C1)
                    .buildChannel(Glyph.Code_20111.C2)
                    .buildChannel(Glyph.Code_20111.C3)
                    .buildChannel(Glyph.Code_20111.C4)
                    .buildChannel(Glyph.Code_20111.D1_1)
            }
            Common.is22111() -> {
                builder.buildChannel(Glyph.Code_22111.A1)
                    .buildChannel(Glyph.Code_22111.A2)
                    .buildChannel(Glyph.Code_22111.C1_1)
                    .buildChannel(Glyph.Code_22111.C2)
                    .buildChannel(Glyph.Code_22111.D1_1)
            }
            Common.is23111() || Common.is23113() || Build.MODEL.contains("142", ignoreCase = true) -> {
                for (i in 1..24) {
                    try {
                        val f = Glyph.Code_23111::class.java.getField("C_$i").getInt(null)
                        builder.buildChannel(f)
                    } catch (_: Exception) {}
                }
            }
            Common.is24111() || Build.MODEL.contains("059", ignoreCase = true) -> {
                for (i in 1..20) {
                    try {
                        val f = Glyph.Code_24111::class.java.getField("C_$i").getInt(null)
                        builder.buildChannel(f)
                    } catch (_: Exception) {}
                }
            }
            Common.is25131() || Build.MODEL.contains("009", ignoreCase = true) -> {
                builder.buildChannelA()
            }
            Common.is25111() -> {
                builder.buildChannelA()
            }
            else -> {
                builder.buildChannelA().buildChannelC()
            }
        }
    }

    /**
     * Builds a full-device urgency pulse frame with cycles and timing configured:
     *  - Phone (1) & (2): Camera outer light and Charging line light
     *  - Phone (2a): Right-side straight strip (Channel C)
     *  - Phone (3a): Right-side arc strip (Channel C)
     *  - Phone (4a): Camera outer light (Channel A)
     */
    private fun buildFullFrame(): GlyphFrame? {
        return try {
            val builder = glyphManager?.getGlyphFrameBuilder() ?: GlyphFrame.Builder()
            builder.buildCycles(3).buildPeriod(600).buildInterval(100)

            when {
                // Phone (1): Camera outer light (A1) & Charging line light (C1..C4, D1_1)
                Common.is20111() -> {
                    builder.buildChannel(Glyph.Code_20111.A1)
                        .buildChannel(Glyph.Code_20111.C1)
                        .buildChannel(Glyph.Code_20111.C2)
                        .buildChannel(Glyph.Code_20111.C3)
                        .buildChannel(Glyph.Code_20111.C4)
                        .buildChannel(Glyph.Code_20111.D1_1)
                }
                // Phone (2): Camera outer light (A1, A2) & Charging line light (C1_1..C1_16)
                Common.is22111() -> {
                    builder.buildChannel(Glyph.Code_22111.A1)
                        .buildChannel(Glyph.Code_22111.A2)
                        .buildChannel(Glyph.Code_22111.C1_1)
                        .buildChannel(Glyph.Code_22111.C2)
                        .buildChannel(Glyph.Code_22111.D1_1)
                }
                Common.is23111() || Common.is23113() || Build.MODEL.contains("142", ignoreCase = true) -> {
                    builder.buildChannel(Glyph.Code_23111.A)
                        .buildChannel(Glyph.Code_23111.B)
                        .buildChannelC()
                }
                // Phone (3a): Right-side arc strip (Channel C)
                Common.is24111() || Build.MODEL.contains("059", ignoreCase = true) -> {
                    builder.buildChannelC()
                    for (i in 1..20) {
                        try {
                            val f = Glyph.Code_24111::class.java.getField("C_$i").getInt(null)
                            builder.buildChannel(f)
                        } catch (_: Exception) {}
                    }
                }
                // Phone (4a): Camera outer light (Channel A)
                Common.is25131() || Build.MODEL.contains("009", ignoreCase = true) -> {
                    builder.buildChannelA()
                    builder.buildChannel(Glyph.Code_25131.A_1)
                        .buildChannel(Glyph.Code_25131.A_2)
                        .buildChannel(Glyph.Code_25131.A_3)
                        .buildChannel(Glyph.Code_25131.A_4)
                }
                Common.is25111() -> {
                    builder.buildChannelA()
                }
                else -> {
                    builder.buildChannelA().buildChannelC()
                }
            }
            builder.build()
        } catch (e: Exception) {
            Log.e(TAG, "buildFullFrame: ${e.message}")
            null
        }
    }

    /**
     * Generates a "P" letter bitmap for Dot Matrix on Nothing Phone 3 / 4a Pro / Matrix devices.
     */
    private fun buildMatrixP(matrixLength: Int): IntArray {
        val totalSize = matrixLength * matrixLength
        val matrix = IntArray(totalSize) { 0 }
        val brightness = 4095

        fun setPixel(r: Int, c: Int) {
            if (r in 0 until matrixLength && c in 0 until matrixLength) {
                matrix[r * matrixLength + c] = brightness
            }
        }

        if (matrixLength == 13) {
            // 13x13 Dot Matrix (Phone 3 Pro / 4a Pro / 25111p)
            // Vertical stem of P (col 3, rows 2..10)
            for (r in 2..10) setPixel(r, 3)
            // Top horizontal bar of P (row 2, cols 4..7)
            for (c in 4..7) setPixel(2, c)
            // Right vertical curve of P (cols 8, rows 3..5)
            for (r in 3..5) setPixel(r, 8)
            // Middle horizontal bar of P (row 6, cols 4..7)
            for (c in 4..7) setPixel(6, c)
        } else if (matrixLength == 25) {
            // 25x25 Dot Matrix (23112 / Special Matrix Edition)
            // Double-wide vertical stem (cols 6..7, rows 4..20)
            for (r in 4..20) {
                setPixel(r, 6)
                setPixel(r, 7)
            }
            // Top loop bar (rows 4..5, cols 8..15)
            for (r in 4..5) {
                for (c in 8..15) setPixel(r, c)
            }
            // Right loop curve (rows 6..10, cols 16..17)
            for (r in 6..10) {
                setPixel(r, 16)
                setPixel(r, 17)
            }
            // Middle loop bar (rows 11..12, cols 8..15)
            for (r in 11..12) {
                for (c in 8..15) setPixel(r, c)
            }
        } else if (matrixLength > 0) {
            val startCol = matrixLength / 4
            val endCol = (matrixLength * 3) / 4
            val midRow = matrixLength / 2
            for (r in (matrixLength / 6) until (matrixLength * 5 / 6)) {
                setPixel(r, startCol)
            }
            for (c in startCol..endCol) {
                setPixel(matrixLength / 6, c)
                setPixel(midRow, c)
            }
            for (r in (matrixLength / 6)..midRow) {
                setPixel(r, endCol)
            }
        }
        return matrix
    }

    /** True only on genuine Nothing Phone hardware. */
    private fun isNothingPhone(): Boolean =
        Build.MANUFACTURER.equals("Nothing", ignoreCase = true) ||
        Build.BRAND.equals("Nothing", ignoreCase = true) ||
        Build.MODEL.startsWith("A142", ignoreCase = true) || // Phone (2a)
        Build.MODEL.startsWith("AIN142", ignoreCase = true) ||
        Build.MODEL.startsWith("A063", ignoreCase = true) || // Phone (1)
        Build.MODEL.startsWith("A065", ignoreCase = true) || // Phone (2)
        Build.MODEL.startsWith("AIN065", ignoreCase = true) ||
        Build.MODEL.startsWith("A059", ignoreCase = true) || // Phone (3a)
        Build.MODEL.startsWith("A024", ignoreCase = true) || // Dot Matrix 2a
        Build.MODEL.startsWith("A069", ignoreCase = true) || // Phone (3 / 3 Pro)
        Build.MODEL.startsWith("A009", ignoreCase = true)    // Phone (4a)
}
