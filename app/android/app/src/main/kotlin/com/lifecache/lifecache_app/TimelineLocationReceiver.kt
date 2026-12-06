package com.lifecache.lifecache_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationManager
import android.os.Build
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

/**
 * Battery-friendly 24/7 Always-On Background Timeline Receiver (Google Maps Timeline style).
 * Wakes briefly on significant location changes (>150m / >=10m) even when Smriti is closed,
 * reverse-geocodes a human place name on-device, and appends to private local storage
 * (`bg_timeline_visits.jsonl`) to be woven seamlessly into SQLite on next open.
 */
class TimelineLocationReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_LOCATION_UPDATE = "com.lifecache.lifecache_app.ACTION_LOCATION_UPDATE"
        const val VISITS_FILE = "bg_timeline_visits.jsonl"
        private val bgExec = Executors.newSingleThreadExecutor()
    }

    override fun onReceive(context: Context, intent: Intent) {
        val helper = CalendarUsageHelper(context.applicationContext)
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            if (helper.hasBackgroundLocationPermission()) {
                helper.startBackgroundTimelineTracking()
            }
            return
        }

        val location: Location? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED, Location::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED)
        }
        if (location == null) return

        val pending = goAsync()
        bgExec.execute {
            try {
                appendVisit(context.applicationContext, helper, location)
            } catch (_: Throwable) {
            } finally {
                pending.finish()
            }
        }
    }

    private fun appendVisit(context: Context, helper: CalendarUsageHelper, loc: Location) {
        val prefs = context.getSharedPreferences("smriti_bg_timeline", Context.MODE_PRIVATE)
        val lastLat = java.lang.Double.longBitsToDouble(prefs.getLong("last_lat", 0L))
        val lastLon = java.lang.Double.longBitsToDouble(prefs.getLong("last_lon", 0L))
        val lastMs = prefs.getLong("last_ms", 0L)
        val nowMs = if (loc.time > 0) loc.time else System.currentTimeMillis()

        // Deduplicate: ignore jitter < 120m within 15 minutes
        if (lastMs > 0 && nowMs - lastMs < 15 * 60_000L) {
            val dist = FloatArray(1)
            Location.distanceBetween(lastLat, lastLon, loc.latitude, loc.longitude, dist)
            if (dist[0] < 120f) return
        }

        val place = helper.reverseGeocodeSync(loc.latitude, loc.longitude) ?: "Recorded Stop"
        val obj = JSONObject().apply {
            put("id", "bg-loc-$nowMs")
            put("lat", loc.latitude)
            put("lon", loc.longitude)
            put("timeMs", nowMs)
            put("accuracy", loc.accuracy.toDouble())
            put("speed", if (loc.hasSpeed()) loc.speed.toDouble() else 0.0)
            put("placeName", place)
        }
        val file = File(context.filesDir, VISITS_FILE)
        synchronized(TimelineLocationReceiver::class.java) {
            file.appendText(obj.toString() + "\n")
        }
        prefs.edit()
            .putLong("last_lat", java.lang.Double.doubleToRawLongBits(loc.latitude))
            .putLong("last_lon", java.lang.Double.doubleToRawLongBits(loc.longitude))
            .putLong("last_ms", nowMs)
            .apply()
    }
}
