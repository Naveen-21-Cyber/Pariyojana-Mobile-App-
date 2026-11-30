package com.navii.pariyojana

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.util.Log
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * PariyojanaWidget — 2x2 Android home screen widget (v2 — Quick Capture).
 *
 * Displays 4 live stats: Ideas / Projects / Papers / Jobs
 * + a ⚡ Quick Capture button that opens the Idea Vault capture screen directly.
 *
 * Data flow:
 *   Flutter → HomeWidget.saveWidgetData → SharedPreferences
 *   → onUpdate broadcasts → updateWidget() reads & renders
 *
 * Deep-link scheme: pariyojana://quickcapture
 *   Handled by MainActivity via go_router route `/ideas/capture?source=widget`
 */
class PariyojanaWidget : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        Log.i(TAG, "onReceive: action=${intent.action}")
        val appWidgetManager = AppWidgetManager.getInstance(context)
        val ids = appWidgetManager.getAppWidgetIds(ComponentName(context, PariyojanaWidget::class.java))
        if (ids != null && ids.isNotEmpty()) {
            val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
            for (id in ids) {
                updateWidget(context, appWidgetManager, id, prefs)
            }
        }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        val appWidgetManager = AppWidgetManager.getInstance(context)
        val ids = appWidgetManager.getAppWidgetIds(ComponentName(context, PariyojanaWidget::class.java))
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        for (id in ids) {
            updateWidget(context, appWidgetManager, id, prefs)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        Log.i(TAG, "onUpdate: updating ${appWidgetIds.size} widgets")
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId, widgetData)
        }
    }

    companion object {
        private const val TAG = "PariyojanaWidget"
        // Deep-link URI — go_router must register this path in the Flutter app
        private const val QUICK_CAPTURE_URI = "pariyojana://quickcapture"

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            widgetData: SharedPreferences? = null
        ) {
            try {
                val ideaCount    = resolveCount(context, widgetData, "pariyojana_idea_count",    "pariyojana_ideas_count")
                val projectCount = resolveCount(context, widgetData, "pariyojana_project_count", "pariyojana_projects_count")
                val paperCount   = resolveCount(context, widgetData, "pariyojana_paper_count",   "pariyojana_papers_count")
                val jobCount     = resolveCount(context, widgetData, "pariyojana_job_count",     "pariyojana_jobs_count")

                Log.i(TAG, "updateWidget id=$appWidgetId: ideas=$ideaCount, proj=$projectCount, papers=$paperCount, jobs=$jobCount")

                val views = RemoteViews(context.packageName, R.layout.pariyojana_widget)
                views.setTextViewText(R.id.widget_idea_count,    ideaCount.toString())
                views.setTextViewText(R.id.widget_project_count, projectCount.toString())
                views.setTextViewText(R.id.widget_paper_count,   paperCount.toString())
                views.setTextViewText(R.id.widget_job_count,     jobCount.toString())

                // ── Whole-widget tap → open app ──────────────────────────────
                val openAppIntent = Intent(context, MainActivity::class.java).apply {
                    action = Intent.ACTION_MAIN
                    addCategory(Intent.CATEGORY_LAUNCHER)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                val openAppPi = PendingIntent.getActivity(
                    context, 0, openAppIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_container, openAppPi)

                // ── ⚡ Quick Capture tap → deep-link to Idea Vault capture ───
                val captureIntent = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse(QUICK_CAPTURE_URI),
                    context,
                    MainActivity::class.java
                ).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                val capturePi = PendingIntent.getActivity(
                    context, 10, captureIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_quick_capture_btn, capturePi)

                appWidgetManager.updateAppWidget(appWidgetId, views)

            } catch (e: Exception) {
                Log.e(TAG, "Error updating PariyojanaWidget: ${e.message}", e)
                try {
                    val fallback = RemoteViews(context.packageName, R.layout.pariyojana_widget)
                    appWidgetManager.updateAppWidget(appWidgetId, fallback)
                } catch (fe: Exception) {
                    Log.e(TAG, "Fallback inflate failed: ${fe.message}")
                }
            }
        }

        /** Tries primary key, then alias key, then all known pref namespaces. */
        internal fun resolveCount(
            context: Context,
            prefs: SharedPreferences?,
            primaryKey: String,
            aliasKey: String
        ): Int {
            val fromPrimary = getAnyInt(prefs, primaryKey)
            if (fromPrimary >= 0) return fromPrimary
            val fromAlias = getAnyInt(prefs, aliasKey)
            if (fromAlias >= 0) return fromAlias

            val v = readIntFromPrefs(context, primaryKey)
            if (v >= 0) return v
            val va = readIntFromPrefs(context, aliasKey)
            if (va >= 0) return va
            return 0
        }

        private fun getAnyInt(prefs: SharedPreferences?, key: String): Int {
            if (prefs == null || !prefs.contains(key)) return -1
            return try {
                prefs.getInt(key, -1)
            } catch (_: Exception) {
                try { prefs.getLong(key, -1L).toInt() }
                catch (_: Exception) {
                    try { prefs.getString(key, null)?.toIntOrNull() ?: -1 }
                    catch (_: Exception) { -1 }
                }
            }
        }

        private fun readIntFromPrefs(context: Context, key: String): Int {
            val prefNames = arrayOf("HomeWidgetPreferences", "com.navii.pariyojana", "FlutterSharedPreferences")
            val altKey = "flutter.$key"
            for (prefName in prefNames) {
                val p = context.getSharedPreferences(prefName, Context.MODE_PRIVATE)
                val v = getAnyInt(p, key); if (v >= 0) return v
                val av = getAnyInt(p, altKey); if (av >= 0) return av
            }
            return 0
        }
    }
}
