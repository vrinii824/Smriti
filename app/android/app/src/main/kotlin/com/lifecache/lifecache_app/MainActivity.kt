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

    private val ioExecutor = Executors.newFixedThreadPool(3)
    private val geocodeExecutor = Executors.newSingleThreadExecutor()
    private lateinit var calUsage: CalendarUsageHelper
    private lateinit var mediaShare: MediaShareHelper
    private var signalChannel: MethodChannel? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private var pendingPermRequested: List<String> = emptyList()
    private var pendingDocResult: MethodChannel.Result? = null
    private val inboundSharedQueue = Collections.synchronizedList(mutableListOf<Map<String, Any?>>())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        calUsage = CalendarUsageHelper(this)
        mediaShare = MediaShareHelper(this)
        captureInboundShare(intent)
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

        signalChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).also { ch ->
            ch.setMethodCallHandler { call, result -> handleSignalCall(call, result) }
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
                ioExecutor.execute {
                    val rows = calUsage.readCalendarEvents(back, forward)
                    runOnUiThread { result.success(rows) }
                }
            }
            "getLocation" -> {
                ioExecutor.execute {
                    val loc = calUsage.getBestLastLocation()
                    runOnUiThread { result.success(loc) }
                }
            }
            "reverseGeocode" -> {
                val lat = call.argument<Double>("lat") ?: 0.0
                val lon = call.argument<Double>("lon") ?: 0.0
                geocodeExecutor.execute {
                    val name = calUsage.reverseGeocodeSync(lat, lon)
                    runOnUiThread { result.success(name) }
                }
            }
            "hasUsageAccess" -> result.success(calUsage.hasUsageStatsAccess())
            "openUsageSettings" -> {
                calUsage.openUsageStatsSettings()
                result.success(true)
            }
            "importAppUsage" -> {
                val hours = call.argument<Int>("hoursBack") ?: 24
                ioExecutor.execute {
                    val sessions = calUsage.readAppUsageSessions(hours)
                    runOnUiThread { result.success(sessions) }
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
            "permissionStatus" -> {
                result.success(
                    mapOf(
                        "calendar" to calUsage.hasPermission(Manifest.permission.READ_CALENDAR),
                        "mic" to calUsage.hasPermission(Manifest.permission.RECORD_AUDIO),
                        "location" to (calUsage.hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
                            calUsage.hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)),
                        "usage" to calUsage.hasUsageStatsAccess()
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
        }
    }

    override fun onDestroy() {
        mediaShare.release()
        ioExecutor.shutdown()
        geocodeExecutor.shutdown()
        super.onDestroy()
    }
}
