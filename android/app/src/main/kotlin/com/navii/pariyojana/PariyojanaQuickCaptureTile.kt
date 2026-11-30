package com.navii.pariyojana

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

/**
 * Quick Settings Tile — "Quick Capture"
 *
 * User adds this tile once from Quick Settings edit panel.
 * Tap: launches pariyojana://quickcapture deep-link (even from lock screen).
 * No sensitive data is exposed in the tile label.
 *
 * Manifest entry (add to AndroidManifest.xml):
 *   <service
 *       android:name=".PariyojanaQuickCaptureTile"
 *       android:label="Quick Capture"
 *       android:icon="@drawable/ic_tile_capture"
 *       android:permission="android.permission.BIND_QUICK_SETTINGS_TILE"
 *       android:exported="true">
 *     <intent-filter>
 *       <action android:name="android.service.quicksettings.action.QS_TILE" />
 *     </intent-filter>
 *   </service>
 */
@RequiresApi(Build.VERSION_CODES.N)
class PariyojanaQuickCaptureTile : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        qsTile?.apply {
            state = Tile.STATE_ACTIVE
            label = "Quick Capture"
            contentDescription = "Open Pariyojana Quick Capture"
            updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        val uri    = Uri.parse("pariyojana://quickcapture")
        val intent = Intent(Intent.ACTION_VIEW, uri).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            setPackage(packageName)
        }
        // On Android 14+ use startActivityAndCollapse(PendingIntent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pi = PendingIntent.getActivity(
                this, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            startActivityAndCollapse(pi)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
