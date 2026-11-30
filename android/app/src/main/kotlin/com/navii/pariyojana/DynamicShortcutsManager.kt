package com.navii.pariyojana

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import androidx.annotation.RequiresApi
import android.util.Log

/**
 * Dynamic App Shortcuts — long-press the home screen icon.
 *
 * 3 shortcuts registered on each app launch:
 *   1. Quick Capture  -> pariyojana://quickcapture
 *   2. My Streak      -> pariyojana://streak
 *   3. Projects       -> pariyojana://projects
 *
 * Streak shortcut subtitle is updated dynamically with current streak day count.
 * No sensitive vault data is written to shortcut labels.
 *
 * Call [DynamicShortcutsManager.register(context, streakDays)] from
 * MainActivity.onCreate().
 */
@RequiresApi(Build.VERSION_CODES.N_MR1)
object DynamicShortcutsManager {

    private const val TAG = "DynShortcuts"

    private const val SHORTCUT_CAPTURE  = "shortcut_capture"
    private const val SHORTCUT_STREAK   = "shortcut_streak"
    private const val SHORTCUT_PROJECTS = "shortcut_projects"

    /**
     * Registers (or updates) the 3 dynamic shortcuts.
     * @param streakDays current streak day count, shown in streak shortcut subtitle.
     */
    fun register(context: Context, streakDays: Int = 0) {
        val manager = context.getSystemService(ShortcutManager::class.java) ?: return
        try {
            val shortcuts = buildList(context, streakDays)
            manager.dynamicShortcuts = shortcuts
            Log.i(TAG, "Registered ${shortcuts.size} shortcuts (streakDays=$streakDays)")
        } catch (e: Exception) {
            Log.w(TAG, "register failed: ${e.message}")
        }
    }

    /** Update only the streak shortcut subtitle without rebuilding all shortcuts. */
    fun updateStreakDay(context: Context, streakDays: Int) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        val manager = context.getSystemService(ShortcutManager::class.java) ?: return
        try {
            val updated = buildStreakShortcut(context, streakDays)
            manager.updateShortcuts(listOf(updated))
            Log.i(TAG, "Updated streak shortcut to day=$streakDays")
        } catch (e: Exception) {
            Log.w(TAG, "updateStreakDay failed: ${e.message}")
        }
    }

    private fun getActiveLauncherComponent(context: Context): ComponentName {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setPackage(context.packageName)
        val resolveInfo = pm.resolveActivity(intent, 0)
        return if (resolveInfo != null) {
            ComponentName(context.packageName, resolveInfo.activityInfo.name)
        } else {
            ComponentName(context.packageName, "${context.packageName}.MainActivity")
        }
    }

    // -------------------------------------------------------------------------

    private fun buildList(context: Context, streakDays: Int): List<ShortcutInfo> = listOf(
        buildDeepLinkShortcut(
            context = context,
            id      = SHORTCUT_CAPTURE,
            label   = "Quick Capture",
            uri     = "pariyojana://quickcapture",
        ),
        buildStreakShortcut(context, streakDays),
        buildDeepLinkShortcut(
            context = context,
            id      = SHORTCUT_PROJECTS,
            label   = "Projects",
            uri     = "pariyojana://projects",
        ),
    )

    private fun buildStreakShortcut(context: Context, streakDays: Int): ShortcutInfo {
        val label = if (streakDays > 0) "My Streak ($streakDays d)" else "My Streak"
        return buildDeepLinkShortcut(
            context = context,
            id      = SHORTCUT_STREAK,
            label   = label,
            uri     = "pariyojana://streak",
        )
    }

    private fun buildDeepLinkShortcut(
        context: Context,
        id:      String,
        label:   String,
        uri:     String,
    ): ShortcutInfo {
        val launcherComponent = getActiveLauncherComponent(context)
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri)).apply {
            component = launcherComponent
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return ShortcutInfo.Builder(context, id)
            .setActivity(launcherComponent)
            .setShortLabel(label)
            .setLongLabel(label)
            .setIcon(Icon.createWithResource(context, R.mipmap.ic_launcher))
            .setIntent(intent)
            .build()
    }
}
