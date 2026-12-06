package com.lifecache.lifecache_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Dedicated Android Foreground Service (`dataSync`) that downloads local GGUF AI
 * Minds reliably in the background — even when Smriti is minimized or the screen
 * is locked — with a live progress bar & Cancel button in the notification shade.
 */
class ModelDownloadService : Service() {

    companion object {
        const val CHANNEL_ID = "smriti_model_download"
        const val NOTIF_ID = 4202
        const val PREFS = "smriti_model_dl_prefs"

        const val ACTION_START = "com.lifecache.lifecache_app.DL_START"
        const val ACTION_CANCEL = "com.lifecache.lifecache_app.DL_CANCEL"

        const val EXTRA_ID = "id"
        const val EXTRA_NAME = "name"
        const val EXTRA_URL = "url"
        const val EXTRA_DEST = "dest"
        const val EXTRA_SIZE = "sizeBytes"

        private val cancelled = AtomicBoolean(false)
        @Volatile
        private var currentId: String? = null

        fun start(
            context: Context,
            id: String,
            name: String,
            url: String,
            destPath: String,
            sizeBytes: Long
        ) {
            val intent = Intent(context, ModelDownloadService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_ID, id)
                putExtra(EXTRA_NAME, name)
                putExtra(EXTRA_URL, url)
                putExtra(EXTRA_DEST, destPath)
                putExtra(EXTRA_SIZE, sizeBytes)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun cancel(context: Context, id: String? = null) {
            if (id == null || id == currentId) {
                cancelled.set(true)
            }
            val intent = Intent(context, ModelDownloadService::class.java).apply {
                action = ACTION_CANCEL
                if (id != null) putExtra(EXTRA_ID, id)
            }
            runCatching { context.startService(intent) }
        }

        fun readState(context: Context): Map<String, Any?> {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            return mapOf(
                "id" to p.getString("id", ""),
                "name" to p.getString("name", ""),
                "state" to p.getString("state", "idle"),
                "received" to p.getLong("received", 0L),
                "total" to p.getLong("total", 0L),
                "speedMbps" to p.getFloat("speedMbps", 0f).toDouble(),
                "error" to p.getString("error", "")
            )
        }
    }

    private val dlExecutor = Executors.newSingleThreadExecutor()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        when (intent?.action) {
            ACTION_CANCEL -> {
                cancelled.set(true)
                val cid = intent.getStringExtra(EXTRA_ID) ?: currentId.orEmpty()
                saveState(cid, "", "cancelled", 0L, 0L, 0.0, "Download paused. You can resume anytime.")
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START -> {
                val id = intent.getStringExtra(EXTRA_ID).orEmpty()
                val name = intent.getStringExtra(EXTRA_NAME).orEmpty().ifEmpty { "Offline Mind" }
                val url = intent.getStringExtra(EXTRA_URL).orEmpty()
                val dest = intent.getStringExtra(EXTRA_DEST).orEmpty()
                val expectedSize = intent.getLongExtra(EXTRA_SIZE, 0L)
                if (id.isEmpty() || url.isEmpty() || dest.isEmpty()) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                cancelled.set(false)
                currentId = id
                saveState(id, name, "downloading", 0L, expectedSize, 0.0, "")
                val notif = buildProgressNotif(name, 0, "Connecting…", indeterminate = true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
                } else {
                    startForeground(NOTIF_ID, notif)
                }
                dlExecutor.execute { runDownload(id, name, url, dest, expectedSize) }
            }
        }
        return START_NOT_STICKY
    }

    private fun runDownload(id: String, name: String, urlStr: String, destPath: String, expectedSize: Long) {
        val target = File(destPath)
        target.parentFile?.mkdirs()
        val part = File("$destPath.part")
        var conn: HttpURLConnection? = null
        try {
            if (part.exists()) part.delete()
            conn = openFollowingRedirects(urlStr, 8)
            val code = conn.responseCode
            if (code !in 200..299) {
                throw Exception("HTTP $code")
            }
            val contentLen = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                conn.contentLengthLong
            } else {
                conn.contentLength.toLong()
            }
            val total = if (contentLen > 0L) contentLen else expectedSize

            var received = 0L
            val startMs = System.currentTimeMillis()
            var lastUiMs = 0L
            val buf = ByteArray(64 * 1024)

            conn.inputStream.use { input ->
                FileOutputStream(part).use { out ->
                    while (true) {
                        if (cancelled.get()) {
                            runCatching { part.delete() }
                            saveState(id, name, "cancelled", received, total, 0.0, "Paused download for $name.")
                            return
                        }
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        received += n
                        val now = System.currentTimeMillis()
                        if (now - lastUiMs >= 450L || (total > 0 && received >= total)) {
                            lastUiMs = now
                            val elapsedSec = ((now - startMs) / 1000.0).coerceAtLeast(0.25)
                            val mbps = (received / (1024.0 * 1024.0)) / elapsedSec
                            val pct = if (total > 0) ((received * 100L) / total).toInt().coerceIn(0, 100) else 0
                            saveState(id, name, "downloading", received, total, mbps, "")
                            val recMb = String.format("%.1f", received / (1024.0 * 1024.0))
                            val totMb = if (total > 0) String.format("%.0f MB", total / (1024.0 * 1024.0)) else "…"
                            val spd = String.format("%.1f MB/s", mbps)
                            updateNotif(buildProgressNotif(name, pct, "$recMb / $totMb · $spd", indeterminate = total <= 0))
                        }
                    }
                    out.flush()
                }
            }

            // Validate GGUF magic header ('G','G','U','F') and minimum size
            val partLen = part.length()
            val header = ByteArray(4)
            part.inputStream().use { it.read(header) }
            val isGguf = header[0] == 0x47.toByte() && header[1] == 0x47.toByte() &&
                header[2] == 0x55.toByte() && header[3] == 0x46.toByte()
            val minOk = if (expectedSize > 0) (expectedSize * 0.90).toLong() else 20L * 1024L * 1024L
            if (!isGguf || partLen < minOk) {
                runCatching { part.delete() }
                saveState(id, name, "error", 0L, total, 0.0, "Download was incomplete or interrupted. Please retry on Wi-Fi.")
                showFinishedNotif("$name download incomplete", "Tap to retry in Smriti.")
                return
            }
            if (target.exists()) target.delete()
            if (!part.renameTo(target)) {
                part.copyTo(target, overwrite = true)
                part.delete()
            }
            saveState(id, name, "done", partLen, partLen, 0.0, "")
            showFinishedNotif("$name ready offline!", "100% on-device AI is downloaded and ready in Smriti.")
        } catch (e: Exception) {
            runCatching { part.delete() }
            if (!cancelled.get()) {
                val msg = "Connect to Wi-Fi or mobile data to finish downloading $name (${e.message ?: "network error"})."
                saveState(id, name, "error", 0L, expectedSize, 0.0, msg)
                showFinishedNotif("$name download paused", "Check internet and tap Retry in Smriti.")
            }
        } finally {
            runCatching { conn?.disconnect() }
            currentId = null
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    private fun openFollowingRedirects(urlStr: String, maxHops: Int): HttpURLConnection {
        var current = urlStr
        repeat(maxHops) {
            val conn = (URL(current).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 30_000
                readTimeout = 180_000
                setRequestProperty("User-Agent", "Smriti-Android/4.5")
            }
            val code = conn.responseCode
            if (code == 301 || code == 302 || code == 303 || code == 307 || code == 308) {
                val loc = conn.getHeaderField("Location") ?: return conn
                conn.disconnect()
                current = URL(URL(current), loc).toString()
            } else {
                return conn
            }
        }
        throw Exception("Too many redirects")
    }

    private fun saveState(
        id: String,
        name: String,
        state: String,
        received: Long,
        total: Long,
        speedMbps: Double,
        error: String
    ) {
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("id", id)
            .putString("name", name)
            .putString("state", state)
            .putLong("received", received)
            .putLong("total", total)
            .putFloat("speedMbps", speedMbps.toFloat())
            .putString("error", error)
            .apply()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "Offline AI Mind Downloads",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Downloads on-device AI brains reliably in the background."
                    setShowBadge(false)
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    private fun buildProgressNotif(name: String, pct: Int, sub: String, indeterminate: Boolean) =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Downloading $name · $pct%")
            .setContentText(sub)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setProgress(100, pct, indeterminate)
            .setContentIntent(
                PendingIntent.getActivity(
                    this,
                    4210,
                    Intent(this, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            .addAction(
                0,
                "Cancel",
                PendingIntent.getService(
                    this,
                    4211,
                    Intent(this, ModelDownloadService::class.java).apply { action = ACTION_CANCEL },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            .build()

    private fun updateNotif(n: android.app.Notification) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_ID, n)
    }

    private fun showFinishedNotif(title: String, body: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val openPi = PendingIntent.getActivity(
            this,
            4212,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val n = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(openPi)
            .build()
        nm.notify(NOTIF_ID + 1, n)
    }

    override fun onDestroy() {
        dlExecutor.shutdownNow()
        super.onDestroy()
    }
}
