package com.lifecache.lifecache_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.database.ContentObserver
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.MediaStore
import androidx.core.app.NotificationCompat

/**
 * Transparent Opt-In Background Capture Foreground Service for Smriti:
 *  - Shows an always-visible persistent notification while capture is active so the user
 *    always knows what is running on-device.
 *  - Exposes real Pause, Resume, and Open action buttons right inside the notification shade
 *    so the user can pause/resume capture without even opening Smriti.
 *  - Respects per-source opt-in toggles (Location, Photo Auto-Scan, On-Device OCR) + Pause-All.
 */
class SmritiCaptureService : Service() {

    companion object {
        const val PREFS = "smriti_capture_prefs"
        const val KEY_BG_LOC = "bg_location"
        const val KEY_BG_PHOTOS = "bg_photos"
        const val KEY_BG_OCR = "bg_ocr"
        const val KEY_PAUSED = "bg_paused"
        const val KEY_NEW_PHOTOS_FLAG = "bg_new_photos_detected"

        const val ACTION_START_OR_UPDATE = "com.lifecache.lifecache_app.CAPTURE_START_OR_UPDATE"
        const val ACTION_PAUSE = "com.lifecache.lifecache_app.CAPTURE_PAUSE"
        const val ACTION_RESUME = "com.lifecache.lifecache_app.CAPTURE_RESUME"
        const val ACTION_STOP = "com.lifecache.lifecache_app.CAPTURE_STOP"

        private const val CHANNEL_ID = "smriti_capture_status"
        private const val NOTIF_ID = 4205

        @Volatile
        var isRunning: Boolean = false
            private set

        fun readState(context: Context): Map<String, Any> {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            return mapOf(
                "bgLocation" to p.getBoolean(KEY_BG_LOC, false),
                "bgPhotos" to p.getBoolean(KEY_BG_PHOTOS, false),
                "bgOcr" to p.getBoolean(KEY_BG_OCR, true),
                "paused" to p.getBoolean(KEY_PAUSED, false),
                "serviceRunning" to isRunning,
                "newPhotosDetected" to p.getBoolean(KEY_NEW_PHOTOS_FLAG, false)
            )
        }

        fun clearNewPhotosFlag(context: Context) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_NEW_PHOTOS_FLAG, false)
                .apply()
        }

        fun saveAndSync(
            context: Context,
            bgLocation: Boolean,
            bgPhotos: Boolean,
            bgOcr: Boolean,
            paused: Boolean
        ) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean(KEY_BG_LOC, bgLocation)
                .putBoolean(KEY_BG_PHOTOS, bgPhotos)
                .putBoolean(KEY_BG_OCR, bgOcr)
                .putBoolean(KEY_PAUSED, paused)
                .apply()

            val shouldRun = bgLocation || bgPhotos
            val intent = Intent(context, SmritiCaptureService::class.java).apply {
                action = if (shouldRun) ACTION_START_OR_UPDATE else ACTION_STOP
            }
            if (shouldRun) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    runCatching { context.startForegroundService(intent) }
                } else {
                    runCatching { context.startService(intent) }
                }
            } else {
                runCatching { context.stopService(intent) }
            }
        }
    }

    private lateinit var helper: CalendarUsageHelper
    private var mediaObserver: ContentObserver? = null

    override fun onCreate() {
        super.onCreate()
        helper = CalendarUsageHelper(applicationContext)
        createChannel()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        when (intent?.action) {
            ACTION_PAUSE -> {
                prefs.edit().putBoolean(KEY_PAUSED, true).apply()
            }
            ACTION_RESUME -> {
                prefs.edit().putBoolean(KEY_PAUSED, false).apply()
            }
            ACTION_STOP -> {
                stopTrackingWork()
                isRunning = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
                stopSelf()
                return START_NOT_STICKY
            }
        }

        val bgLoc = prefs.getBoolean(KEY_BG_LOC, false)
        val bgPhotos = prefs.getBoolean(KEY_BG_PHOTOS, false)
        val bgOcr = prefs.getBoolean(KEY_BG_OCR, true)
        val paused = prefs.getBoolean(KEY_PAUSED, false)

        if (!bgLoc && !bgPhotos) {
            stopTrackingWork()
            isRunning = false
            stopSelf()
            return START_NOT_STICKY
        }

        val notif = buildNotification(bgLoc, bgPhotos, bgOcr, paused)
        startForegroundCompat(notif, includeLocation = bgLoc && helper.hasForegroundLocationPermission())
        isRunning = true

        if (paused) {
            stopTrackingWork()
        } else {
            if (bgLoc && helper.hasForegroundLocationPermission()) {
                helper.startBackgroundTimelineTracking()
            } else {
                stopLocationUpdatesOnly()
            }
            if (bgPhotos) {
                registerPhotoObserver()
            } else {
                unregisterPhotoObserver()
            }
        }

        return START_STICKY
    }

    private fun startForegroundCompat(notification: Notification, includeLocation: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val fgsType = if (includeLocation) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION or ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            }
            runCatching { startForeground(NOTIF_ID, notification, fgsType) }
                .onFailure { startForeground(NOTIF_ID, notification) }
        } else {
            startForeground(NOTIF_ID, notification)
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Smriti Background Capture",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows when Smriti is recording on-device location or scanning new photos, with instant Pause/Resume controls."
                setShowBadge(false)
            }
            nm.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(bgLoc: Boolean, bgPhotos: Boolean, bgOcr: Boolean, paused: Boolean): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openPi = PendingIntent.getActivity(this, 100, openIntent, piFlags)

        val toggleIntent = Intent(this, SmritiCaptureService::class.java).apply {
            action = if (paused) ACTION_RESUME else ACTION_PAUSE
        }
        val togglePi = PendingIntent.getService(this, 101, toggleIntent, piFlags)

        val activeList = mutableListOf<String>()
        if (bgLoc) activeList.add("Location")
        if (bgPhotos) activeList.add(if (bgOcr) "Photos + OCR" else "Photos")
        val sourcesText = if (activeList.isEmpty()) "None" else activeList.joinToString(" · ")

        val title = if (paused) "Smriti Capture Paused" else "Smriti Recording On-Device"
        val body = if (paused) {
            "All background capture is paused · Tap Resume anytime"
        } else {
            "Active: $sourcesText · 100% Private (0 KB Cloud)"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openPi)
            .addAction(
                0,
                if (paused) "Resume" else "Pause",
                togglePi
            )
            .addAction(
                0,
                "Open",
                openPi
            )
            .build()
    }

    private fun registerPhotoObserver() {
        if (mediaObserver != null) return
        val obs = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) {
                super.onChange(selfChange)
                getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .putBoolean(KEY_NEW_PHOTOS_FLAG, true)
                    .apply()
            }
        }
        runCatching {
            contentResolver.registerContentObserver(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                true,
                obs
            )
            mediaObserver = obs
        }
    }

    private fun unregisterPhotoObserver() {
        val obs = mediaObserver ?: return
        mediaObserver = null
        runCatching { contentResolver.unregisterContentObserver(obs) }
    }

    private fun stopLocationUpdatesOnly() {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return
        val intent = Intent(this, TimelineLocationReceiver::class.java).apply {
            action = TimelineLocationReceiver.ACTION_LOCATION_UPDATE
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pi = PendingIntent.getBroadcast(this, 4199, intent, flags)
        runCatching { lm.removeUpdates(pi) }
    }

    private fun stopTrackingWork() {
        stopLocationUpdatesOnly()
        unregisterPhotoObserver()
    }

    override fun onDestroy() {
        stopTrackingWork()
        isRunning = false
        super.onDestroy()
    }
}
