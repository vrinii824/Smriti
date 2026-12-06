package com.lifecache.lifecache_app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Collections
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {

    private val channelName = "com.lifecache/signals"
    private val reqPermCode = 4101
    private val reqDocCode = 4102
    private val reqJsonCode = 4103
    private var pendingJsonResult: MethodChannel.Result? = null

    private val ioExecutor = Executors.newFixedThreadPool(3)
    private val geocodeExecutor = Executors.newSingleThreadExecutor()
    private lateinit var calUsage: CalendarUsageHelper
    private lateinit var mediaShare: MediaShareHelper
    private lateinit var photoVision: PhotoVisionHelper
    private var signalChannel: MethodChannel? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private var pendingPermRequested: List<String> = emptyList()
    private var pendingDocResult: MethodChannel.Result? = null
    private val inboundSharedQueue = Collections.synchronizedList(mutableListOf<Map<String, Any?>>())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        calUsage = CalendarUsageHelper(this)
        mediaShare = MediaShareHelper(this)
        photoVision = PhotoVisionHelper(this)
        captureInboundShare(intent)
        if (calUsage.hasBackgroundLocationPermission()) {
            calUsage.startBackgroundTimelineTracking()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureInboundShare(intent)
    }

    private fun captureInboundShare(src: Intent?) {
        if (src == null || src.action != Intent.ACTION_SEND) return
        val mime = src.type ?: return
        if (mime.startsWith("text/")) {
            val txt = src.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            if (!txt.isNullOrEmpty()) {
                inboundSharedQueue.add(mapOf("kind" to "text", "text" to txt, "mime" to mime))
            }
        } else {
            val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                src.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                src.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (uri != null) {
                ioExecutor.execute {
                    val copied = mediaShare.copyPickedDocument(uri)
                    if (copied != null) {
                        inboundSharedQueue.add(
                            mapOf(
                                "kind" to if (mime.startsWith("image/")) "image" else "document",
                                "text" to (copied["name"] ?: "Shared item"),
                                "path" to copied["path"],
                                "mime" to mime
                            )
                        )
                        runOnUiThread { signalChannel?.invokeMethod("onSharedItemReady", null) }
                    }
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!::calUsage.isInitialized) calUsage = CalendarUsageHelper(this)
        if (!::mediaShare.isInitialized) mediaShare = MediaShareHelper(this)
        if (!::photoVision.isInitialized) photoVision = PhotoVisionHelper(this)

        signalChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).also { ch ->
            ch.setMethodCallHandler { call, result ->
                try {
                    handleSignalCall(call, result)
                } catch (t: Throwable) {
                    runCatching { result.error("NATIVE_ERR", t.message ?: t.javaClass.simpleName, null) }
                }
            }
        }
    }

    private fun runIo(result: MethodChannel.Result, fallback: Any? = null, block: () -> Any?) {
        ioExecutor.execute {
            val value = try {
                block()
            } catch (_: Throwable) {
                fallback
            }
            runOnUiThread { runCatching { result.success(value) } }
        }
    }

    private fun handleSignalCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestPermissions" -> {
                val names = call.argument<List<String>>("permissions") ?: emptyList()
                val isLocationPair = names.any { it == Manifest.permission.ACCESS_FINE_LOCATION || it == Manifest.permission.ACCESS_COARSE_LOCATION }
                val alreadyOk = if (isLocationPair) {
                    names.any { calUsage.hasPermission(it) }
                } else {
                    names.all { calUsage.hasPermission(it) }
                }
                if (alreadyOk || names.isEmpty()) {
                    result.success(true)
                } else {
                    pendingPermResult?.success(false)
                    pendingPermResult = result
                    pendingPermRequested = names
                    ActivityCompat.requestPermissions(this, names.toTypedArray(), reqPermCode)
                }
            }
            "importCalendar" -> {
                val back = call.argument<Int>("daysBack") ?: 14
                val forward = call.argument<Int>("daysForward") ?: 3
                runIo(result, emptyList<Map<String, Any?>>()) {
                    calUsage.readCalendarEvents(back, forward)
                }
            }
            "getLocation" -> {
                val preferFresh = call.argument<Boolean>("preferFresh") ?: true
                runIo(result, null) {
                    calUsage.getBestLastLocation(preferFresh)
                }
            }
            "requestBackgroundLocation" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                    val ok = calUsage.hasForegroundLocationPermission()
                    if (ok) calUsage.startBackgroundTimelineTracking()
                    result.success(ok)
                } else if (calUsage.hasBackgroundLocationPermission()) {
                    calUsage.startBackgroundTimelineTracking()
                    result.success(true)
                } else if (!calUsage.hasForegroundLocationPermission()) {
                    pendingPermResult?.success(false)
                    pendingPermResult = result
                    pendingPermRequested = listOf(
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION
                    )
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(
                            Manifest.permission.ACCESS_FINE_LOCATION,
                            Manifest.permission.ACCESS_COARSE_LOCATION
                        ),
                        reqPermCode
                    )
                } else {
                    pendingPermResult?.success(false)
                    pendingPermResult = result
                    pendingPermRequested = listOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                        reqPermCode
                    )
                }
            }
            "startBackgroundTracking" -> {
                result.success(calUsage.startBackgroundTimelineTracking())
            }
            "drainBackgroundVisits" -> {
                runIo(result, emptyList<Map<String, Any?>>()) {
                    calUsage.drainBackgroundVisits()
                }
            }
            "openAppSettings" -> {
                calUsage.openAppSettings()
                result.success(true)
            }
            "analyzePhoto" -> {
                val mediaId = call.argument<String>("mediaPath").orEmpty()
                if (mediaId.isEmpty()) {
                    result.success(emptyMap<String, Any?>())
                } else {
                    runIo(result, emptyMap<String, Any?>()) {
                        photoVision.analyzeMedia(mediaId)
                    }
                }
            }
            "reverseGeocode" -> {
                val lat = call.argument<Double>("lat") ?: 0.0
                val lon = call.argument<Double>("lon") ?: 0.0
                geocodeExecutor.execute {
                    val name = try { calUsage.reverseGeocodeSync(lat, lon) } catch (_: Throwable) { null }
                    runOnUiThread { runCatching { result.success(name) } }
                }
            }
            "hasUsageAccess" -> result.success(calUsage.hasUsageStatsAccess())
            "openUsageSettings" -> {
                calUsage.openUsageStatsSettings()
                result.success(true)
            }
            "importAppUsage" -> {
                val hours = call.argument<Int>("hoursBack") ?: 24
                runIo(result, emptyList<Map<String, Any?>>()) {
                    calUsage.readAppUsageSessions(hours)
                }
            }
            "importRecentDocuments" -> {
                val hours = call.argument<Int>("hoursBack") ?: 168
                runIo(result, emptyList<Map<String, Any?>>()) {
                    calUsage.readRecentDocuments(hours)
                }
            }
            "importRecentVoiceNotes" -> {
                val hours = call.argument<Int>("hoursBack") ?: 168
                runIo(result, emptyList<Map<String, Any?>>()) {
                    calUsage.readRecentVoiceNotes(hours)
                }
            }
            "importRecentSms" -> {
                val hours = call.argument<Int>("hoursBack") ?: 72
                runIo(result, emptyList<Map<String, Any?>>()) {
                    calUsage.readRecentSms(hours)
                }
            }
            "hasAllFilesAccess" -> result.success(calUsage.hasAllFilesAccess())
            "openAllFilesAccessSettings" -> {
                calUsage.openAllFilesAccessSettings()
                result.success(true)
            }
            "startModelDownload" -> {
                val id = call.argument<String>("id").orEmpty()
                val name = call.argument<String>("name").orEmpty()
                val url = call.argument<String>("url").orEmpty()
                val dest = call.argument<String>("destPath").orEmpty()
                val sizeBytes = (call.argument<Number>("sizeBytes"))?.toLong() ?: 0L
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    !calUsage.hasPermission(Manifest.permission.POST_NOTIFICATIONS)
                ) {
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        4110
                    )
                }
                ModelDownloadService.start(this, id, name, url, dest, sizeBytes)
                result.success(true)
            }
            "cancelModelDownload" -> {
                val id = call.argument<String>("id")
                ModelDownloadService.cancel(this, id)
                result.success(true)
            }
            "getModelDownloadState" -> {
                result.success(ModelDownloadService.readState(this))
            }
            "hasNotificationAccess" -> {
                result.success(SmritiNotificationListener.isEnabled(this))
            }
            "openNotificationSettings" -> {
                SmritiNotificationListener.openSettings(this)
                result.success(true)
            }
            "drainCapturedMessages" -> {
                runIo(result, emptyList<Map<String, Any?>>()) {
                    SmritiNotificationListener.drainCapturedMessages(this)
                }
            }
            "startVoice" -> {
                if (!calUsage.hasPermission(Manifest.permission.RECORD_AUDIO)) {
                    result.error("NO_MIC", "Microphone permission required", null)
                } else {
                    ioExecutor.execute {
                        runCatching { mediaShare.startVoiceNote() }
                            .onSuccess { p -> runOnUiThread { result.success(p) } }
                            .onFailure { e -> runOnUiThread { result.error("REC_ERR", e.message, null) } }
                    }
                }
            }
            "stopVoice" -> {
                ioExecutor.execute {
                    val res = mediaShare.stopVoiceNote()
                    runOnUiThread { result.success(res) }
                }
            }
            "playVoice" -> {
                val path = call.argument<String>("path").orEmpty()
                val ok = mediaShare.playVoiceNote(path) {
                    runOnUiThread { signalChannel?.invokeMethod("onPlaybackComplete", null) }
                }
                result.success(ok)
            }
            "stopPlayback" -> {
                mediaShare.stopPlayback()
                result.success(true)
            }
            "pickDocument" -> {
                pendingDocResult?.success(null)
                pendingDocResult = result
                val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/pdf", "text/plain", "image/*"))
                }
                startActivityForResult(picker, reqDocCode)
            }
            "openDocument" -> {
                val path = call.argument<String>("path").orEmpty()
                result.success(mediaShare.openDocument(path))
            }
            "pickJsonText" -> {
                pendingJsonResult?.success(null)
                pendingJsonResult = result
                val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain"))
                }
                startActivityForResult(picker, reqJsonCode)
            }
            "configureBackgroundCapture" -> {
                val bgLoc = call.argument<Boolean>("bgLocation") ?: false
                val bgPhotos = call.argument<Boolean>("bgPhotos") ?: false
                val bgOcr = call.argument<Boolean>("bgOcr") ?: true
                val paused = call.argument<Boolean>("paused") ?: false
                if ((bgLoc || bgPhotos) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    !calUsage.hasPermission(Manifest.permission.POST_NOTIFICATIONS)
                ) {
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        4109
                    )
                }
                SmritiCaptureService.saveAndSync(this, bgLoc, bgPhotos, bgOcr, paused)
                result.success(SmritiCaptureService.readState(this))
            }
            "getBackgroundCaptureState" -> {
                val st = SmritiCaptureService.readState(this).toMutableMap()
                st["notificationsAllowed"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    calUsage.hasPermission(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    true
                }
                result.success(st)
            }
            "clearNewPhotosFlag" -> {
                SmritiCaptureService.clearNewPhotosFlag(this)
                result.success(true)
            }
            "drainSharedItems" -> {
                val snap = synchronized(inboundSharedQueue) {
                    val copy = inboundSharedQueue.toList()
                    inboundSharedQueue.clear()
                    copy
                }
                result.success(snap)
            }
            "clearLocalMedia" -> {
                ioExecutor.execute {
                    val ok = mediaShare.clearLocalMedia()
                    runOnUiThread { result.success(ok) }
                }
            }
            "shareText" -> {
                val title = call.argument<String>("title") ?: "Smriti Memory"
                val body = call.argument<String>("body").orEmpty()
                mediaShare.shareText(title, body)
                result.success(true)
            }
            "sharePngBytes" -> {
                val bytes = call.argument<ByteArray>("bytes")
                val title = call.argument<String>("title") ?: "Smriti Story Card"
                val caption = call.argument<String>("caption").orEmpty()
                if (bytes == null || bytes.isEmpty()) {
                    result.success(false)
                } else {
                    ioExecutor.execute {
                        val ok = mediaShare.sharePngBytes(bytes, title, caption)
                        runOnUiThread { result.success(ok) }
                    }
                }
            }
            "permissionStatus" -> {
                val hasAudio = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    calUsage.hasPermission(Manifest.permission.READ_MEDIA_AUDIO)
                } else {
                    calUsage.hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE)
                }
                result.success(
                    mapOf(
                        "calendar" to calUsage.hasPermission(Manifest.permission.READ_CALENDAR),
                        "mic" to calUsage.hasPermission(Manifest.permission.RECORD_AUDIO),
                        "location" to calUsage.hasForegroundLocationPermission(),
                        "backgroundLocation" to calUsage.hasBackgroundLocationPermission(),
                        "usage" to calUsage.hasUsageStatsAccess(),
                        "notifications" to SmritiNotificationListener.isEnabled(this),
                        "allFiles" to calUsage.hasAllFilesAccess(),
                        "sms" to calUsage.hasPermission(Manifest.permission.READ_SMS),
                        "audio" to hasAudio
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    override fun onRequestPermissionsResult(code: Int, perms: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, perms, grants)
        if (code == reqPermCode) {
            val isLocPair = pendingPermRequested.any {
                it == Manifest.permission.ACCESS_FINE_LOCATION || it == Manifest.permission.ACCESS_COARSE_LOCATION
            }
            val ok = if (isLocPair) {
                grants.any { it == PackageManager.PERMISSION_GRANTED }
            } else {
                grants.isNotEmpty() && grants.all { it == PackageManager.PERMISSION_GRANTED }
            }
            if (ok && calUsage.hasForegroundLocationPermission()) {
                calUsage.startBackgroundTimelineTracking()
            }
            pendingPermResult?.success(ok)
            pendingPermResult = null
            pendingPermRequested = emptyList()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqDocCode) {
            val res = pendingDocResult
            pendingDocResult = null
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri != null) {
                ioExecutor.execute {
                    val copied = mediaShare.copyPickedDocument(uri)
                    runOnUiThread { res?.success(copied) }
                }
            } else {
                res?.success(null)
            }
        } else if (requestCode == reqJsonCode) {
            val res = pendingJsonResult
            pendingJsonResult = null
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri != null) {
                ioExecutor.execute {
                    val txt = mediaShare.readUriText(uri)
                    runOnUiThread { res?.success(txt) }
                }
            } else {
                res?.success(null)
            }
        }
    }

    override fun onDestroy() {
        mediaShare.release()
        ioExecutor.shutdown()
        geocodeExecutor.shutdown()
        super.onDestroy()
    }
}
