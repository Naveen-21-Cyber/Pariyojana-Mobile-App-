package com.navii.pariyojana

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import java.util.Calendar
import java.util.Locale
import java.util.UUID

/**
 * Native Android BroadcastReceiver that speaks scheduled Idea Vault reminders
 * aloud via TextToSpeech even when the Flutter UI engine is backgrounded or closed.
 */
class IdeaTtsReminderReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val appContext = context.applicationContext
        val ideaId = intent.getIntExtra(EXTRA_IDEA_ID, 0)
        val rawTitle = intent.getStringExtra(EXTRA_TITLE).orEmpty().trim()
        val rawBody = intent.getStringExtra(EXTRA_BODY).orEmpty().trim()
        val isRecurring = intent.getBooleanExtra(EXTRA_IS_RECURRING, false)
        val hour = intent.getIntExtra(EXTRA_HOUR, 9)
        val minute = intent.getIntExtra(EXTRA_MINUTE, 0)

        if (isRecurring && ideaId != 0) {
            val cal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, hour.coerceIn(0, 23))
                set(Calendar.MINUTE, minute.coerceIn(0, 59))
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            schedule(
                context = appContext,
                ideaId = ideaId,
                title = rawTitle,
                body = rawBody,
                triggerAtMillis = cal.timeInMillis,
                isRecurring = true,
                hour = hour,
                minute = minute,
            )
        }

        val cleanTitle = sanitizeSpeech(rawTitle)
        val cleanBody = sanitizeSpeech(rawBody)
        val speechText = buildString {
            append("Idea reminder")
            if (cleanTitle.isNotEmpty() && !cleanTitle.equals("Idea Reminder", ignoreCase = true)) {
                append(": ")
                append(cleanTitle)
            }
            if (cleanBody.isNotEmpty()) {
                append(". ")
                append(cleanBody)
            }
        }.take(320)

        val pendingResult = goAsync()
        speakAsync(appContext, speechText) {
            try {
                pendingResult.finish()
            } catch (_: Exception) {}
        }
    }

    companion object {
        private const val TAG = "IdeaTtsReminder"
        const val ACTION_SPEAK_REMINDER = "com.navii.pariyojana.IDEA_TTS_REMINDER"
        private const val EXTRA_IDEA_ID = "idea_id"
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_BODY = "body"
        private const val EXTRA_IS_RECURRING = "is_recurring"
        private const val EXTRA_HOUR = "hour"
        private const val EXTRA_MINUTE = "minute"

        private fun sanitizeSpeech(input: String): String {
            return input
                .replace(Regex("[\\u0000-\\u001F]"), " ")
                .replace(Regex("[*_`#~]+"), "")
                .replace(Regex("\\s+"), " ")
                .trim()
        }

        private fun pendingIntentFor(
            context: Context,
            ideaId: Int,
            title: String = "",
            body: String = "",
            isRecurring: Boolean = false,
            hour: Int = 9,
            minute: Int = 0,
            flags: Int,
        ): PendingIntent? {
            val requestCode = 60000 + (kotlin.math.abs(ideaId) % 10000)
            val intent = Intent(context, IdeaTtsReminderReceiver::class.java).apply {
                action = ACTION_SPEAK_REMINDER
                putExtra(EXTRA_IDEA_ID, ideaId)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
                putExtra(EXTRA_IS_RECURRING, isRecurring)
                putExtra(EXTRA_HOUR, hour)
                putExtra(EXTRA_MINUTE, minute)
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                flags or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        fun schedule(
            context: Context,
            ideaId: Int,
            title: String,
            body: String,
            triggerAtMillis: Long,
            isRecurring: Boolean,
            hour: Int,
            minute: Int,
        ) {
            val appCtx = context.applicationContext
            val alarmManager = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pi = pendingIntentFor(
                context = appCtx,
                ideaId = ideaId,
                title = title.take(120),
                body = body.take(240),
                isRecurring = isRecurring,
                hour = hour,
                minute = minute,
                flags = PendingIntent.FLAG_UPDATE_CURRENT,
            ) ?: return
            val safeTriggerAt = maxOf(triggerAtMillis, System.currentTimeMillis() + 1000L)
            try {
                val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    alarmManager.canScheduleExactAlarms()
                } else {
                    true
                }
                if (canExact) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, safeTriggerAt, pi)
                } else {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, safeTriggerAt, pi)
                }
            } catch (se: SecurityException) {
                Log.w(TAG, "Exact alarm fallback: ${se.message}")
                try {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, safeTriggerAt, pi)
                } catch (_: Exception) {}
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule TTS alarm: ${e.message}")
            }
        }

        fun cancel(context: Context, ideaId: Int) {
            val appCtx = context.applicationContext
            val alarmManager = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pi = pendingIntentFor(
                context = appCtx,
                ideaId = ideaId,
                flags = PendingIntent.FLAG_NO_CREATE,
            ) ?: return
            try {
                alarmManager.cancel(pi)
                pi.cancel()
            } catch (e: Exception) {
                Log.w(TAG, "Cancel TTS alarm warning: ${e.message}")
            }
        }

        fun speakAsync(context: Context, text: String, onFinished: () -> Unit = {}) {
            val appCtx = context.applicationContext
            val clean = sanitizeSpeech(text).take(320)
            if (clean.isEmpty()) {
                onFinished()
                return
            }

            val mainHandler = Handler(Looper.getMainLooper())
            var finished = false
            var ttsRef: TextToSpeech? = null

            fun finishOnce() {
                if (finished) return
                finished = true
                try {
                    ttsRef?.stop()
                    ttsRef?.shutdown()
                } catch (_: Exception) {}
                ttsRef = null
                onFinished()
            }

            // Hard 15-second ceiling so BroadcastReceiver PendingResult never hangs.
            val timeoutRunnable = Runnable { finishOnce() }
            mainHandler.postDelayed(timeoutRunnable, 15_000L)

            try {
                lateinit var tts: TextToSpeech
                tts = TextToSpeech(appCtx) { status ->
                    if (status != TextToSpeech.SUCCESS) {
                        mainHandler.removeCallbacks(timeoutRunnable)
                        finishOnce()
                        return@TextToSpeech
                    }
                    try {
                        tts.language = Locale.getDefault()
                        tts.setSpeechRate(1.0f)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                            tts.setAudioAttributes(
                                AudioAttributes.Builder()
                                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                    .build()
                            )
                        }
                        val utteranceId = UUID.randomUUID().toString()
                        tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                            override fun onStart(id: String?) {}
                            override fun onDone(id: String?) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                mainHandler.post { finishOnce() }
                            }
                            @Deprecated("Deprecated in Java")
                            override fun onError(id: String?) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                mainHandler.post { finishOnce() }
                            }
                            override fun onError(id: String?, errorCode: Int) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                mainHandler.post { finishOnce() }
                            }
                        })
                        val rc = tts.speak(clean, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
                        if (rc != TextToSpeech.SUCCESS) {
                            mainHandler.removeCallbacks(timeoutRunnable)
                            finishOnce()
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "TTS speak error: ${e.message}")
                        mainHandler.removeCallbacks(timeoutRunnable)
                        finishOnce()
                    }
                }
                ttsRef = tts
            } catch (e: Exception) {
                Log.w(TAG, "TTS init failed: ${e.message}")
                mainHandler.removeCallbacks(timeoutRunnable)
                finishOnce()
            }
        }
    }
}
