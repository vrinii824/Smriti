package com.lifecache.lifecache_app

import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import java.io.File

class MediaShareHelper(private val context: Context) {

    @Volatile private var recorder: MediaRecorder? = null
    @Volatile private var currentRecordingPath: String? = null
    @Volatile private var recordingStartedMs: Long = 0L
    @Volatile private var player: MediaPlayer? = null

    @Synchronized
    fun startVoiceNote(): String {
        stopPlayback()
        stopVoiceNote()
        val voiceDir = File(context.filesDir, "smriti_voices").apply { mkdirs() }
        val file = File(voiceDir, "voice_${System.currentTimeMillis()}.m4a")
        val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(context)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }
        try {
            mr.setAudioSource(MediaRecorder.AudioSource.MIC)
            mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            mr.setAudioEncodingBitRate(96_000)
            mr.setAudioSamplingRate(24_000)
            mr.setOutputFile(file.absolutePath)
            mr.prepare()
            mr.start()
            recorder = mr
            currentRecordingPath = file.absolutePath
            recordingStartedMs = System.currentTimeMillis()
            return file.absolutePath
        } catch (t: Throwable) {
            runCatching { mr.release() }
            runCatching { if (file.exists()) file.delete() }
            throw t
        }
    }

    @Synchronized
    fun stopVoiceNote(): Map<String, Any?> {
        val path = currentRecordingPath
        val started = recordingStartedMs
        val mr = recorder
        recorder = null
        currentRecordingPath = null
        if (mr != null) {
            runCatching { mr.stop() }
            runCatching { mr.release() }
        }
        val durationSec = ((System.currentTimeMillis() - started).coerceAtLeast(1000L) / 1000L).toInt()
        val f = path?.let { File(it) }
        val exists = f != null && f.exists() && f.length() > 512
        if (!exists && f != null && f.exists()) {
            runCatching { f.delete() }
        }
        return mapOf(
            "path" to if (exists) path else null,
            "durationSec" to durationSec,
            "exists" to exists
        )
    }

    @Synchronized
    fun playVoiceNote(path: String, onDone: () -> Unit): Boolean {
        stopPlayback()
        val f = File(path)
        if (!f.exists()) return false
        val mp = MediaPlayer()
        return try {
            mp.setDataSource(path)
            mp.setOnCompletionListener {
                stopPlayback()
                onDone()
            }
            mp.prepare()
            mp.start()
            player = mp
            true
        } catch (_: Throwable) {
            runCatching { mp.release() }
            false
        }
    }

    @Synchronized
    fun stopPlayback() {
        val mp = player
        player = null
        if (mp != null) {
            runCatching { if (mp.isPlaying) mp.stop() }
            runCatching { mp.release() }
        }
    }

    fun copyPickedDocument(uri: Uri): Map<String, Any?>? {
        return runCatching {
            var displayName = "Document_${System.currentTimeMillis()}"
            context.contentResolver.query(uri, null, null, null, null)?.use { c ->
                val nameIdx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (c.moveToFirst() && nameIdx >= 0) {
                    displayName = c.getString(nameIdx)?.takeIf { it.isNotBlank() } ?: displayName
                }
            }
            val safeName = displayName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val docsDir = File(context.filesDir, "smriti_docs").apply { mkdirs() }
            val outFile = File(docsDir, "${System.currentTimeMillis()}_$safeName")
            val maxBytes = 25L * 1024L * 1024L
            val input = context.contentResolver.openInputStream(uri) ?: return null
            var copied = 0L
            var tooLarge = false
            input.use { ins ->
                outFile.outputStream().use { output ->
                    val buf = ByteArray(16 * 1024)
                    while (true) {
                        val n = ins.read(buf)
                        if (n <= 0) break
                        copied += n
                        if (copied > maxBytes) {
                            tooLarge = true
                            break
                        }
                        output.write(buf, 0, n)
                    }
                }
            }
            if (tooLarge || !outFile.exists() || copied == 0L) {
                runCatching { outFile.delete() }
                return null
            }
            mapOf(
                "name" to displayName,
                "path" to outFile.absolutePath,
                "mime" to (context.contentResolver.getType(uri) ?: "application/octet-stream")
            )
        }.getOrNull()
    }

    fun clearLocalMedia(): Boolean {
        stopPlayback()
        stopVoiceNote()
        var ok = true
        for (sub in listOf("smriti_voices", "smriti_docs")) {
            val d = File(context.filesDir, sub)
            if (d.exists()) {
                ok = d.deleteRecursively() && ok
            }
        }
        return ok
    }

    fun shareText(title: String, body: String) {
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, title)
            putExtra(Intent.EXTRA_TEXT, body)
        }
        val chooser = Intent.createChooser(shareIntent, title).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(chooser)
    }

    fun release() {
        stopPlayback()
        stopVoiceNote()
    }
}
