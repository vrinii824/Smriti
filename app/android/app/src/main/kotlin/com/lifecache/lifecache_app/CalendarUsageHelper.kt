package com.lifecache.lifecache_app

import android.Manifest
import android.app.AppOpsManager
import android.app.PendingIntent
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Environment
import android.os.Process
import android.provider.CalendarContract
import android.provider.MediaStore
import android.provider.Settings
import android.provider.Telephony
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.io.File
import java.nio.file.Files
import java.nio.file.attribute.BasicFileAttributes
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class CalendarUsageHelper(private val context: Context) {

    fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    fun hasForegroundLocationPermission(): Boolean =
        hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
            hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)

    fun hasBackgroundLocationPermission(): Boolean {
        if (!hasForegroundLocationPermission()) return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        } else {
            true
        }
    }

    fun hasAllFilesAccess(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE)
        }

    fun openAllFilesAccessSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            runCatching {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                    data = Uri.parse("package:${context.packageName}")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
            }.onFailure {
                val fallback = Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(fallback)
            }
        } else {
            openAppSettings()
        }
    }

    fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", context.packageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    /**
     * Queries CalendarContract.Instances for genuine personal plans while filtering out
     * read-only public holiday calendars (e.g. "Holidays in India" at 00:00 UTC / 05:30 IST).
     */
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
            CalendarContract.Instances.EVENT_LOCATION,
            CalendarContract.Instances.ALL_DAY,
            CalendarContract.Instances.CALENDAR_DISPLAY_NAME,
            CalendarContract.Instances.OWNER_ACCOUNT,
            CalendarContract.Instances.CALENDAR_ACCESS_LEVEL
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
                val allDayIdx = cursor.getColumnIndex(CalendarContract.Instances.ALL_DAY)
                val calNameIdx = cursor.getColumnIndex(CalendarContract.Instances.CALENDAR_DISPLAY_NAME)
                val ownerIdx = cursor.getColumnIndex(CalendarContract.Instances.OWNER_ACCOUNT)
                val accessIdx = cursor.getColumnIndex(CalendarContract.Instances.CALENDAR_ACCESS_LEVEL)
                if (idIdx < 0 || titleIdx < 0 || startIdx < 0 || endIdx < 0) return@use

                var count = 0
                while (cursor.moveToNext() && count < 90) {
                    val title = cursor.getString(titleIdx)?.trim().orEmpty()
                    if (title.isEmpty()) continue

                    val calName = if (calNameIdx >= 0) cursor.getString(calNameIdx).orEmpty().lowercase(Locale.ROOT) else ""
                    val owner = if (ownerIdx >= 0) cursor.getString(ownerIdx).orEmpty().lowercase(Locale.ROOT) else ""
                    val allDay = if (allDayIdx >= 0) cursor.getInt(allDayIdx) == 1 else false
                    val access = if (accessIdx >= 0) cursor.getInt(accessIdx) else CalendarContract.Calendars.CAL_ACCESS_OWNER

                    val isHolidayCal = owner.contains("holiday@group.v.calendar.google.com") ||
                        owner.contains("#contacts@group.v.calendar.google.com") ||
                        calName.contains("holiday") ||
                        calName.contains("festival") ||
                        calName.contains("observance") ||
                        calName.contains("week number") ||
                        (allDay && access <= CalendarContract.Calendars.CAL_ACCESS_READ)
                    if (isHolidayCal) continue

                    var t0 = cursor.getLong(startIdx)
                    val rawEnd = cursor.getLong(endIdx)
                    var t1 = if (rawEnd > t0) rawEnd else t0 + 3_600_000L

                    if (allDay) {
                        val utcCal = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply { timeInMillis = t0 }
                        val localCal = Calendar.getInstance().apply {
                            set(
                                utcCal.get(Calendar.YEAR),
                                utcCal.get(Calendar.MONTH),
                                utcCal.get(Calendar.DAY_OF_MONTH),
                                9,
                                0,
                                0
                            )
                            set(Calendar.MILLISECOND, 0)
                        }
                        t0 = localCal.timeInMillis
                        t1 = t0 + 3_600_000L
                    }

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

    /**
     * Tracks REAL timestamped app-open instances for ALL major user apps via
     * UsageStatsManager.queryEvents() (down to 4 seconds!) merged with daily UsageStats
     * so File Manager, WhatsApp, PDF/Office Viewers, Chrome, Instagram, YouTube, Gmail,
     * Drive, Maps, GPay, PhonePe, Spotify, ChatGPT & every major app appear accurately!
     */
    fun readAppUsageSessions(hoursBack: Int): List<Map<String, Any?>> {
        if (!hasUsageStatsAccess()) return emptyList()
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return emptyList()
        val endMs = System.currentTimeMillis()
        val startMs = endMs - hoursBack.toLong() * 3_600_000L
        val pm = context.packageManager

        val ignoredPrefixes = listOf(
            context.packageName,
            "com.android.systemui",
            "com.android.launcher",
            "net.oneplus.launcher",
            "com.oppo.launcher",
            "com.oplus.launcher",
            "com.google.android.apps.nexuslauncher",
            "com.android.permissioncontroller",
            "com.google.android.inputmethod",
            "com.android.inputmethod",
            "com.oplus.gesture",
            "com.oplus.screenrecorder",
            "com.android.packageinstaller",
            "com.google.android.packageinstaller"
        )
        fun isIgnored(pkg: String): Boolean =
            pkg == "android" || ignoredPrefixes.any { pkg.startsWith(it) }

        fun appLabel(pkg: String): String = runCatching {
            val info = pm.getApplicationInfo(pkg, 0)
            pm.getApplicationLabel(info).toString().trim().ifEmpty { pkg.substringAfterLast('.') }
        }.getOrDefault(pkg.substringAfterLast('.'))

        val sessions = mutableListOf<Map<String, Any?>>()
        val seenPkgs = mutableSetOf<String>()
        runCatching {
            val evs = usm.queryEvents(startMs, endMs)
            val event = UsageEvents.Event()
            var openPkg: String? = null
            var openStart = 0L
            fun emitSession(pkg: String, sMs: Long, eMs: Long) {
                val dur = (eMs - sMs).coerceAtMost(2 * 3_600_000L)
                if (dur < 4_000L) return
                val prev = sessions.lastOrNull()
                if (prev != null && prev["packageName"] == pkg && (sMs - (prev["endMs"] as Long)) < 30_000L) {
                    val mergedDur = (eMs - (prev["startMs"] as Long)).coerceAtMost(2 * 3_600_000L)
                    sessions[sessions.lastIndex] = prev.toMutableMap().apply {
                        put("endMs", eMs)
                        put("seconds", (mergedDur / 1000L).coerceAtLeast(4L))
                        put("minutes", (mergedDur / 60_000L))
                    }
                    return
                }
                seenPkgs.add(pkg)
                sessions.add(
                    mapOf(
                        "id" to "app-$pkg-${sMs / 30_000L}",
                        "appName" to appLabel(pkg),
                        "packageName" to pkg,
                        "startMs" to sMs,
                        "endMs" to sMs + dur,
                        "seconds" to (dur / 1000L).coerceAtLeast(4L),
                        "minutes" to (dur / 60_000L)
                    )
                )
            }
            while (evs.hasNextEvent()) {
                evs.getNextEvent(event)
                val pkg = event.packageName ?: continue
                if (isIgnored(pkg)) continue
                val type = event.eventType
                val isResumed = type == UsageEvents.Event.ACTIVITY_RESUMED ||
                    @Suppress("DEPRECATION") (type == UsageEvents.Event.MOVE_TO_FOREGROUND)
                val isPaused = type == UsageEvents.Event.ACTIVITY_PAUSED ||
                    @Suppress("DEPRECATION") (type == UsageEvents.Event.MOVE_TO_BACKGROUND)
                if (isResumed) {
                    if (openPkg != null && openPkg != pkg) {
                        emitSession(openPkg!!, openStart, event.timeStamp)
                    }
                    openPkg = pkg
                    openStart = event.timeStamp
                } else if (isPaused && openPkg == pkg) {
                    emitSession(pkg, openStart, event.timeStamp)
                    openPkg = null
                    openStart = 0L
                }
            }
            if (openPkg != null && endMs - openStart >= 4_000L) {
                emitSession(openPkg!!, openStart, endMs)
            }
        }

        // Merge with daily UsageStats so NO major app opened today is ever missed!
        runCatching {
            val stats = usm.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, startMs, endMs).orEmpty()
            for (s in stats.sortedByDescending { it.lastTimeUsed }) {
                if (s.totalTimeInForeground < 10_000L || s.lastTimeUsed < startMs) continue
                if (isIgnored(s.packageName) || s.packageName in seenPkgs) continue
                val durMs = s.totalTimeInForeground.coerceAtMost(2 * 3_600_000L)
                val endT = s.lastTimeUsed
                val startT = (endT - durMs).coerceAtLeast(startMs)
                seenPkgs.add(s.packageName)
                sessions.add(
                    mapOf(
                        "id" to "app-${s.packageName}-${endT / 60_000L}",
                        "appName" to appLabel(s.packageName),
                        "packageName" to s.packageName,
                        "startMs" to startT,
                        "endMs" to endT,
                        "seconds" to (durMs / 1000L).coerceAtLeast(10L),
                        "minutes" to (durMs / 60_000L)
                    )
                )
            }
        }
        return sessions.sortedByDescending { it["endMs"] as Long }.take(60)
    }

    /**
     * Discovers real documents (PDF, PPT, PPTX, DOC, DOCX, XLS, XLSX, TXT, CSV)
     * opened, downloaded, or received via WhatsApp, Telegram, Chrome, or File Manager!
     * Uses BOTH direct filesystem scan (with lastAccessTime!) across WhatsApp Documents,
     * Downloads & Documents folders AND MediaStore.Files.
     */
    fun readRecentDocuments(hoursBack: Int = 168): List<Map<String, Any?>> {
        val cutoffMs = System.currentTimeMillis() - hoursBack.toLong() * 3_600_000L
        val cutoffSec = cutoffMs / 1000L
        val allowedExt = setOf("pdf", "ppt", "pptx", "doc", "docx", "xls", "xlsx", "txt", "csv", "rtf", "epub", "odt")
        val out = mutableListOf<Map<String, Any?>>()
        val seenKeys = mutableSetOf<String>()

        val root = Environment.getExternalStorageDirectory()
        val scanDirs = listOf(
            File(root, "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents") to "WhatsApp",
            File(root, "WhatsApp/Media/WhatsApp Documents") to "WhatsApp",
            File(root, "Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Business Documents") to "WhatsApp Business",
            File(root, "Download") to "Downloads",
            File(root, "Documents") to "Documents",
            File(root, "Telegram/Telegram Documents") to "Telegram"
        )
        fun scanDocDir(dir: File, sourceLabel: String, depth: Int) {
            if (depth > 2 || !dir.exists() || !dir.isDirectory) return
            val children = runCatching { dir.listFiles() }.getOrNull() ?: return
            for (f in children) {
                if (f.isDirectory) {
                    if (!f.name.startsWith(".") && f.name != "Private") {
                        scanDocDir(f, sourceLabel, depth + 1)
                    }
                    continue
                }
                val ext = f.extension.lowercase(Locale.ROOT)
                if (ext !in allowedExt) continue
                var bestMs = f.lastModified()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    runCatching {
                        val attrs = Files.readAttributes(f.toPath(), BasicFileAttributes::class.java)
                        val accMs = attrs.lastAccessTime().toMillis()
                        if (accMs > bestMs) bestMs = accMs
                    }
                }
                if (bestMs < cutoffMs) continue
                val key = "${f.name.lowercase(Locale.ROOT)}|${f.length()}"
                if (!seenKeys.add(key)) continue
                out.add(
                    mapOf(
                        "id" to "doc-fs-${f.absolutePath.hashCode()}-${bestMs / 60_000L}",
                        "name" to f.name,
                        "ext" to ext.uppercase(Locale.ROOT),
                        "sourceFolder" to sourceLabel,
                        "timeMs" to bestMs,
                        "uri" to f.absolutePath,
                        "mime" to mimeForExt(ext)
                    )
                )
            }
        }
        for ((d, label) in scanDirs) {
            scanDocDir(d, label, 0)
        }

        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns._ID,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.DATE_MODIFIED,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.SIZE
        )
        runCatching {
            context.contentResolver.query(
                uri,
                projection,
                "${MediaStore.Files.FileColumns.DATE_MODIFIED} >= ?",
                arrayOf(cutoffSec.toString()),
                "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
            )?.use { c ->
                val idIdx = c.getColumnIndex(MediaStore.Files.FileColumns._ID)
                val nameIdx = c.getColumnIndex(MediaStore.Files.FileColumns.DISPLAY_NAME)
                val modIdx = c.getColumnIndex(MediaStore.Files.FileColumns.DATE_MODIFIED)
                val mimeIdx = c.getColumnIndex(MediaStore.Files.FileColumns.MIME_TYPE)
                val sizeIdx = c.getColumnIndex(MediaStore.Files.FileColumns.SIZE)
                if (idIdx < 0 || nameIdx < 0 || modIdx < 0) return@use
                while (c.moveToNext() && out.size < 45) {
                    val name = c.getString(nameIdx)?.trim().orEmpty()
                    val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
                    if (name.isEmpty() || ext !in allowedExt) continue
                    val sz = if (sizeIdx >= 0) c.getLong(sizeIdx) else 0L
                    val key = "${name.lowercase(Locale.ROOT)}|$sz"
                    if (!seenKeys.add(key)) continue
                    val id = c.getLong(idIdx)
                    val modMs = c.getLong(modIdx) * 1000L
                    val contentUri = ContentUris.withAppendedId(uri, id).toString()
                    val mime = if (mimeIdx >= 0) c.getString(mimeIdx) else null
                    out.add(
                        mapOf(
                            "id" to "doc-ms-$id",
                            "name" to name,
                            "ext" to ext.uppercase(Locale.ROOT),
                            "sourceFolder" to "Files",
                            "timeMs" to modMs,
                            "uri" to contentUri,
                            "mime" to (mime ?: mimeForExt(ext))
                        )
                    )
                }
            }
        }
        return out.sortedByDescending { it["timeMs"] as Long }.take(35)
    }

    private fun mimeForExt(ext: String): String = when (ext) {
        "pdf" -> "application/pdf"
        "ppt" -> "application/vnd.ms-powerpoint"
        "pptx" -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        "doc" -> "application/msword"
        "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        "xls" -> "application/vnd.ms-excel"
        "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        "txt", "csv" -> "text/plain"
        else -> "application/octet-stream"
    }

    /**
     * Automatically discovers real voice recordings from BOTH direct filesystem folders
     * (WhatsApp Voice Notes .opus behind .nomedia, OnePlus/OxygenOS Recorder, Telegram Audio)
     * AND Android MediaStore.Audio!
     */
    fun readRecentVoiceNotes(hoursBack: Int = 168): List<Map<String, Any?>> {
        val cutoffMs = System.currentTimeMillis() - hoursBack.toLong() * 3_600_000L
        val cutoffSec = cutoffMs / 1000L
        val audioExts = setOf("m4a", "opus", "ogg", "amr", "aac", "wav", "mp3", "3gp", "3gpp")
        val out = mutableListOf<Map<String, Any?>>()
        val seenKeys = mutableSetOf<String>()

        val root = Environment.getExternalStorageDirectory()
        val voiceDirs = listOf(
            File(root, "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Voice Notes") to "WhatsApp Voice Note",
            File(root, "WhatsApp/Media/WhatsApp Voice Notes") to "WhatsApp Voice Note",
            File(root, "Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Audio") to "WhatsApp Audio",
            File(root, "Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Business Voice Notes") to "WhatsApp Voice Note",
            File(root, "Recordings") to "Phone Recorder",
            File(root, "Music/Recordings") to "Phone Recorder",
            File(root, "Sounds") to "Phone Recorder",
            File(root, "Recorder") to "Phone Recorder",
            File(root, "CallRecordings") to "Call Recording",
            File(root, "Telegram/Telegram Audio") to "Telegram Voice"
        )
        fun scanVoiceDir(dir: File, sourceLabel: String, depth: Int) {
            if (depth > 2 || !dir.exists() || !dir.isDirectory) return
            val children = runCatching { dir.listFiles() }.getOrNull() ?: return
            for (f in children) {
                if (f.isDirectory) {
                    if (!f.name.startsWith(".")) scanVoiceDir(f, sourceLabel, depth + 1)
                    continue
                }
                val ext = f.extension.lowercase(Locale.ROOT)
                if (ext !in audioExts) continue
                val modMs = f.lastModified()
                if (modMs < cutoffMs) continue
                val key = "${f.name.lowercase(Locale.ROOT)}|${f.length()}"
                if (!seenKeys.add(key)) continue
                val estSec = (f.length() / 4000L).coerceIn(2L, 900L)
                out.add(
                    mapOf(
                        "id" to "voice-fs-${f.absolutePath.hashCode()}",
                        "name" to "$sourceLabel · ${f.nameWithoutExtension}",
                        "timeMs" to modMs,
                        "durationSec" to estSec,
                        "uri" to f.absolutePath
                    )
                )
            }
        }
        for ((d, label) in voiceDirs) {
            scanVoiceDir(d, label, 0)
        }

        val hasAudioPerm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            hasPermission(Manifest.permission.READ_MEDIA_AUDIO)
        } else {
            hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        if (hasAudioPerm) {
            val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            val projection = arrayOf(
                MediaStore.Audio.Media._ID,
                MediaStore.Audio.Media.DISPLAY_NAME,
                MediaStore.Audio.Media.DATE_MODIFIED,
                MediaStore.Audio.Media.DURATION,
                MediaStore.Audio.Media.RELATIVE_PATH,
                MediaStore.Audio.Media.SIZE
            )
            runCatching {
                context.contentResolver.query(
                    uri,
                    projection,
                    "${MediaStore.Audio.Media.DATE_MODIFIED} >= ?",
                    arrayOf(cutoffSec.toString()),
                    "${MediaStore.Audio.Media.DATE_MODIFIED} DESC"
                )?.use { c ->
                    val idIdx = c.getColumnIndex(MediaStore.Audio.Media._ID)
                    val nameIdx = c.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
                    val modIdx = c.getColumnIndex(MediaStore.Audio.Media.DATE_MODIFIED)
                    val durIdx = c.getColumnIndex(MediaStore.Audio.Media.DURATION)
                    val pathIdx = c.getColumnIndex(MediaStore.Audio.Media.RELATIVE_PATH)
                    val sizeIdx = c.getColumnIndex(MediaStore.Audio.Media.SIZE)
                    if (idIdx < 0 || nameIdx < 0 || modIdx < 0) return@use
                    while (c.moveToNext() && out.size < 35) {
                        val name = c.getString(nameIdx)?.trim().orEmpty()
                        val relPath = if (pathIdx >= 0) c.getString(pathIdx).orEmpty().lowercase(Locale.ROOT) else ""
                        val durMs = if (durIdx >= 0) c.getLong(durIdx) else 0L
                        val sz = if (sizeIdx >= 0) c.getLong(sizeIdx) else 0L
                        val lowName = name.lowercase(Locale.ROOT)
                        val looksLikeVoice = relPath.contains("record") ||
                            relPath.contains("voice") ||
                            relPath.contains("whatsapp") ||
                            relPath.contains("sound") ||
                            relPath.contains("call") ||
                            lowName.contains("record") ||
                            lowName.contains("voice") ||
                            lowName.contains("audio") ||
                            lowName.startsWith("ptt-") ||
                            lowName.endsWith(".amr") ||
                            lowName.endsWith(".opus") ||
                            lowName.endsWith(".m4a") ||
                            lowName.endsWith(".aac") ||
                            lowName.endsWith(".wav")
                        if (!looksLikeVoice || durMs > 25 * 60_000L) continue
                        val key = "$lowName|$sz"
                        if (!seenKeys.add(key)) continue
                        val id = c.getLong(idIdx)
                        val modMs = c.getLong(modIdx) * 1000L
                        val contentUri = ContentUris.withAppendedId(uri, id).toString()
                        out.add(
                            mapOf(
                                "id" to "voice-ms-$id",
                                "name" to name,
                                "timeMs" to modMs,
                                "durationSec" to (durMs / 1000L).coerceAtLeast(1L),
                                "uri" to contentUri
                            )
                        )
                    }
                }
            }
        }
        return out.sortedByDescending { it["timeMs"] as Long }.take(25)
    }

    /**
     * Reads recent personal SMS messages (inbox & sent, last 72h) via Android Telephony.Sms,
     * filtering out OTPs & bank debit/credit spam strictly on-device.
     */
    fun readRecentSms(hoursBack: Int = 72): List<Map<String, Any?>> {
        if (!hasPermission(Manifest.permission.READ_SMS)) return emptyList()
        val cutoffMs = System.currentTimeMillis() - hoursBack.toLong() * 3_600_000L
        val out = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE,
            Telephony.Sms.TYPE
        )
        runCatching {
            context.contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                projection,
                "${Telephony.Sms.DATE} >= ?",
                arrayOf(cutoffMs.toString()),
                "${Telephony.Sms.DATE} DESC"
            )?.use { c ->
                val idIdx = c.getColumnIndex(Telephony.Sms._ID)
                val addrIdx = c.getColumnIndex(Telephony.Sms.ADDRESS)
                val bodyIdx = c.getColumnIndex(Telephony.Sms.BODY)
                val dateIdx = c.getColumnIndex(Telephony.Sms.DATE)
                val typeIdx = c.getColumnIndex(Telephony.Sms.TYPE)
                if (idIdx < 0 || bodyIdx < 0 || dateIdx < 0) return@use
                while (c.moveToNext() && out.size < 25) {
                    val addr = if (addrIdx >= 0) c.getString(addrIdx)?.trim().orEmpty() else ""
                    val body = c.getString(bodyIdx)?.trim().orEmpty()
                    if (body.length < 3) continue
                    val low = "$addr $body".lowercase(Locale.ROOT)
                    if (low.contains("otp") ||
                        low.contains("one-time") ||
                        low.contains("verification code") ||
                        low.contains("debited") ||
                        low.contains("credited") ||
                        low.contains("a/c ") ||
                        low.contains("acct ") ||
                        low.contains("upi ref")
                    ) {
                        continue
                    }
                    val id = c.getLong(idIdx)
                    val timeMs = c.getLong(dateIdx)
                    val smsType = if (typeIdx >= 0) c.getInt(typeIdx) else Telephony.Sms.MESSAGE_TYPE_INBOX
                    val dir = if (smsType == Telephony.Sms.MESSAGE_TYPE_SENT) "Sent SMS" else "SMS"
                    val label = if (addr.isNotEmpty()) "$dir ($addr): ${body.take(160)}" else "$dir: ${body.take(160)}"
                    out.add(
                        mapOf(
                            "id" to "sms-$id",
                            "sender" to addr,
                            "text" to label,
                            "timeMs" to timeMs
                        )
                    )
                }
            }
        }
        return out
    }

    /**
     * Fetches a FRESH live GPS/Network fix (on Android 11+ via getCurrentLocation with 3.5s
     * timeout) and gracefully falls back to freshest last-known fix if indoors/offline.
     */
    @Suppress("MissingPermission")
    fun getBestLastLocation(preferFresh: Boolean = true): Map<String, Any?>? {
        if (!hasForegroundLocationPermission()) return null
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        var chosen: Location? = null
        val now = System.currentTimeMillis()

        if (preferFresh && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val candidates = listOfNotNull(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && lm.isProviderEnabled(LocationManager.FUSED_PROVIDER))
                    LocationManager.FUSED_PROVIDER else null,
                if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) LocationManager.NETWORK_PROVIDER else null,
                if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) LocationManager.GPS_PROVIDER else null
            )
            val provider = candidates.firstOrNull()
            if (provider != null) {
                val latch = CountDownLatch(1)
                val cancel = CancellationSignal()
                val singleExec = Executors.newSingleThreadExecutor()
                runCatching {
                    lm.getCurrentLocation(provider, cancel, singleExec) { loc ->
                        chosen = loc
                        latch.countDown()
                    }
                    if (!latch.await(3500L, TimeUnit.MILLISECONDS)) {
                        cancel.cancel()
                    }
                }
                singleExec.shutdown()
            }
        }

        if (chosen == null) {
            val providers = lm.getProviders(true)
            var best: Location? = null
            for (provider in providers) {
                val loc = runCatching { lm.getLastKnownLocation(provider) }.getOrNull() ?: continue
                if (best == null || loc.time > best.time) {
                    best = loc
                }
            }
            if (best != null && now - best.time <= 12 * 3_600_000L) {
                chosen = best
            }
        }

        val finalLoc = chosen ?: return null
        val label = reverseGeocodeSync(finalLoc.latitude, finalLoc.longitude)
        return mapOf(
            "lat" to finalLoc.latitude,
            "lon" to finalLoc.longitude,
            "timeMs" to finalLoc.time,
            "accuracy" to finalLoc.accuracy.toDouble(),
            "isFresh" to (now - finalLoc.time <= 120_000L),
            "placeName" to label
        )
    }

    /** Starts battery-friendly 24/7 background location capture (Google Maps Timeline style). */
    @Suppress("MissingPermission")
    fun startBackgroundTimelineTracking(): Boolean {
        if (!hasForegroundLocationPermission()) return false
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        val intent = Intent(context, TimelineLocationReceiver::class.java).apply {
            action = TimelineLocationReceiver.ACTION_LOCATION_UPDATE
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pi = PendingIntent.getBroadcast(context, 4199, intent, flags)
        var started = false
        for (provider in listOf(LocationManager.PASSIVE_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            if (runCatching { lm.isProviderEnabled(provider) }.getOrDefault(false)) {
                runCatching {
                    lm.requestLocationUpdates(provider, 10 * 60_000L, 150f, pi)
                    started = true
                }
            }
        }
        return started
    }

    /** Drains all visits captured while Smriti was closed so they weave cleanly into SQLite. */
    fun drainBackgroundVisits(): List<Map<String, Any?>> {
        val file = File(context.filesDir, TimelineLocationReceiver.VISITS_FILE)
        if (!file.exists()) return emptyList()
        val lines = synchronized(TimelineLocationReceiver::class.java) {
            val content = runCatching { file.readLines() }.getOrDefault(emptyList())
            runCatching { file.writeText("") }
            content
        }
        val out = mutableListOf<Map<String, Any?>>()
        for (line in lines) {
            if (line.isBlank()) continue
            runCatching {
                val j = JSONObject(line)
                out.add(
                    mapOf(
                        "id" to j.optString("id"),
                        "lat" to j.optDouble("lat"),
                        "lon" to j.optDouble("lon"),
                        "timeMs" to j.optLong("timeMs"),
                        "speed" to j.optDouble("speed", 0.0),
                        "placeName" to j.optString("placeName", "Recorded Stop")
                    )
                )
            }
        }
        return out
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
                addr.thoroughfare?.takeIf { it.isNotBlank() && it.length > 3 },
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
