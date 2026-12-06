package com.lifecache.lifecache_app

import android.Manifest
import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Process
import android.provider.CalendarContract
import android.provider.Settings
import androidx.core.content.ContextCompat
import java.util.Locale

class CalendarUsageHelper(private val context: Context) {

    fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    /** Queries CalendarContract.Instances so recurring classes, meetings & routines expand properly. */
    fun readCalendarEvents(daysBack: Int, daysForward: Int): List<Map<String, Any?>> {
        if (!hasPermission(Manifest.permission.READ_CALENDAR)) return emptyList()
        val now = System.currentTimeMillis()
        val startMs = now - daysBack.toLong() * 86_400_000L
        val endMs = now + daysForward.toLong() * 86_400_000L
        val items = mutableListOf<Map<String, Any?>>()

        val uriBuilder = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(uriBuilder, startMs)
        ContentUris.appendId(uriBuilder, endMs)

        val projection = arrayOf(
            CalendarContract.Instances.EVENT_ID,
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.EVENT_LOCATION
        )

        runCatching {
            context.contentResolver.query(
                uriBuilder.build(),
                projection,
                null,
                null,
                "${CalendarContract.Instances.BEGIN} ASC"
            )?.use { cursor ->
                val idIdx = cursor.getColumnIndex(CalendarContract.Instances.EVENT_ID)
                val titleIdx = cursor.getColumnIndex(CalendarContract.Instances.TITLE)
                val startIdx = cursor.getColumnIndex(CalendarContract.Instances.BEGIN)
                val endIdx = cursor.getColumnIndex(CalendarContract.Instances.END)
                val locIdx = cursor.getColumnIndex(CalendarContract.Instances.EVENT_LOCATION)
                if (idIdx < 0 || titleIdx < 0 || startIdx < 0 || endIdx < 0) return@use
                var count = 0
                while (cursor.moveToNext() && count < 90) {
                    val title = cursor.getString(titleIdx)?.trim().orEmpty()
                    if (title.isEmpty()) continue
                    val t0 = cursor.getLong(startIdx)
                    val rawEnd = cursor.getLong(endIdx)
                    val t1 = if (rawEnd > t0) rawEnd else t0 + 3_600_000L
                    val evId = cursor.getLong(idIdx)
                    items.add(
                        mapOf(
                            "id" to "cal-$evId-${t0 / 60_000L}",
                            "title" to title,
                            "startMs" to t0,
                            "endMs" to t1,
                            "location" to if (locIdx >= 0) cursor.getString(locIdx)?.trim()?.takeIf { it.isNotEmpty() } else null
                        )
                    )
                    count++
                }
            }
        }
        return items
    }

    fun hasUsageStatsAccess(): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun openUsageStatsSettings() {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    fun readAppUsageSessions(hoursBack: Int): List<Map<String, Any?>> {
        if (!hasUsageStatsAccess()) return emptyList()
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return emptyList()
        val endMs = System.currentTimeMillis()
        val startMs = endMs - hoursBack.toLong() * 3_600_000L
        val stats = usm.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, startMs, endMs) ?: return emptyList()
        val pm = context.packageManager
        return stats
            .filter { it.totalTimeInForeground >= 60_000L && it.lastTimeUsed >= startMs && it.packageName != context.packageName }
            .sortedByDescending { it.lastTimeUsed }
            .take(25)
            .map { s ->
                val label = runCatching {
                    val info = pm.getApplicationInfo(s.packageName, 0)
                    pm.getApplicationLabel(info).toString()
                }.getOrDefault(s.packageName.substringAfterLast('.'))
                val durMs = s.totalTimeInForeground.coerceAtMost(2 * 3_600_000L)
                val endT = s.lastTimeUsed
                val startT = (endT - durMs).coerceAtLeast(startMs)
                mapOf(
                    "id" to "app-${s.packageName}-${endT / 60_000L}",
                    "appName" to label,
                    "packageName" to s.packageName,
                    "startMs" to startT,
                    "endMs" to endT,
                    "minutes" to (durMs / 60_000L).coerceAtLeast(1L)
                )
            }
    }

    @Suppress("MissingPermission")
    fun getBestLastLocation(): Map<String, Any?>? {
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        if (!fine && !coarse) return null
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        val providers = lm.getProviders(true)
        var best: Location? = null
        val now = System.currentTimeMillis()
        for (provider in providers) {
            val loc = runCatching { lm.getLastKnownLocation(provider) }.getOrNull() ?: continue
            if (best == null || loc.time > best.time) {
                best = loc
            }
        }
        val chosen = best ?: return null
        // Reject fixes older than 6 hours so we never mis-stamp stale locations as now
        if (now - chosen.time > 6 * 3_600_000L) return null
        val label = reverseGeocodeSync(chosen.latitude, chosen.longitude)
        return mapOf(
            "lat" to chosen.latitude,
            "lon" to chosen.longitude,
            "timeMs" to chosen.time,
            "placeName" to label
        )
    }

    @Suppress("DEPRECATION")
    fun reverseGeocodeSync(lat: Double, lon: Double): String? {
        if (!Geocoder.isPresent()) return null
        return runCatching {
            val geocoder = Geocoder(context, Locale.getDefault())
            val results = geocoder.getFromLocation(lat, lon, 1)
            val addr = results?.firstOrNull() ?: return@runCatching null
            val parts = listOfNotNull(
                addr.subLocality?.takeIf { it.isNotBlank() },
                addr.locality?.takeIf { it.isNotBlank() },
                addr.featureName?.takeIf { it.isNotBlank() && it.length > 3 && !it.all { ch -> ch.isDigit() } }
            ).distinct()
            when {
                parts.isNotEmpty() -> parts.take(2).joinToString(", ")
                !addr.adminArea.isNullOrBlank() -> addr.adminArea
                else -> null
            }
        }.getOrNull()
    }
}
