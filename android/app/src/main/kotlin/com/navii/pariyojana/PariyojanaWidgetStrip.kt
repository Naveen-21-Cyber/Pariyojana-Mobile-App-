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
 * PariyojanaWidgetStrip — 4x1 horizontal "Command Strip" home-screen widget (v2).
 *
 * Shows Ideas | Projects | Papers | Jobs counts + ⚡ Quick Capture button.
 * Reuses SharedPreferences written by HomeWidgetService in Flutter.
 *
 * Deep-link scheme: pariyojana://quickcapture
 *   Wired to the ⚡ button; handled by MainActivity via go_router.
 */
class PariyojanaWidgetStrip : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        Log.i(TAG, "onReceive: action=${intent.action}")
        val appWidgetManager = AppWidgetManager.getInstance(context)
        val ids = appWidgetManager.getAppWidgetIds(ComponentName(context, PariyojanaWidgetStrip::class.java))
        if (ids != null && ids.isNotEmpty()) {
            val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
            for (id in ids) {
                updateWidget(context, appWidgetManager, id, prefs)
            }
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
        private const val TAG = "PariyojanaWidgetStrip"
        private const val QUICK_CAPTURE_URI = "pariyojana://quickcapture"

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            widgetData: SharedPreferences? = null
        ) {
            try {
                val ideaCount    = PariyojanaWidget.resolveCount(context, widgetData, "pariyojana_idea_count",    "pariyojana_ideas_count")
                val projectCount = PariyojanaWidget.resolveCount(context, widgetData, "pariyojana_project_count", "pariyojana_projects_count")
                val paperCount   = PariyojanaWidget.resolveCount(context, widgetData, "pariyojana_paper_count",   "pariyojana_papers_count")
                val jobCount     = PariyojanaWidget.resolveCount(context, widgetData, "pariyojana_job_count",     "pariyojana_jobs_count")

                Log.i(TAG, "updateWidget id=$appWidgetId: ideas=$ideaCount, proj=$projectCount, papers=$paperCount, jobs=$jobCount")

                val views = RemoteViews(context.packageName, R.layout.pariyojana_widget_strip)
                views.setTextViewText(R.id.strip_idea_count,    ideaCount.toString())
                views.setTextViewText(R.id.strip_project_count, projectCount.toString())
                views.setTextViewText(R.id.strip_paper_count,   paperCount.toString())
                views.setTextViewText(R.id.strip_job_count,     jobCount.toString())

                // ── Whole-strip tap → open app ──────────────────────────────
                val openAppIntent = Intent(context, MainActivity::class.java).apply {
                    action = Intent.ACTION_MAIN
                    addCategory(Intent.CATEGORY_LAUNCHER)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                val openAppPi = PendingIntent.getActivity(
                    context, 1, openAppIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_strip_container, openAppPi)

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
                    context, 11, captureIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.strip_quick_capture_btn, capturePi)

                appWidgetManager.updateAppWidget(appWidgetId, views)

            } catch (e: Exception) {
                Log.e(TAG, "Error updating PariyojanaWidgetStrip: ${e.message}", e)
                try {
                    val fallback = RemoteViews(context.packageName, R.layout.pariyojana_widget_strip)
                    appWidgetManager.updateAppWidget(appWidgetId, fallback)
                } catch (fe: Exception) {
                    Log.e(TAG, "Fallback inflate failed: ${fe.message}")
                }
            }
        }
    }
}
