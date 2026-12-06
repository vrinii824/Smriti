package com.lifecache.lifecache_app

import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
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
        val mp = MediaPlayer()
        return try {
            if (path.startsWith("content://")) {
                mp.setDataSource(context, Uri.parse(path))
            } else {
                val f = File(path)
                if (!f.exists()) return false
                mp.setDataSource(path)
            }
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

    fun sharePngBytes(pngBytes: ByteArray, title: String, caption: String): Boolean {
        return runCatching {
            val dir = File(context.cacheDir, "smriti_shares").apply { mkdirs() }
            // Keep cache tidy — remove older share cards
            dir.listFiles()?.forEach { old -> runCatching { old.delete() } }
            val outFile = File(dir, "smriti_story_${System.currentTimeMillis()}.png")
            outFile.writeBytes(pngBytes)
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", outFile)
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, title)
                putExtra(Intent.EXTRA_TEXT, caption)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(shareIntent, title).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(chooser)
            true
        }.getOrDefault(false)
    }

    /** Opens an attached or MediaStore document (PDF, PPT, DOCX, text, etc.) in the user's chosen Android viewer. */
    fun openDocument(path: String): Boolean {
        return runCatching {
            val uri: Uri
            val mime: String
            if (path.startsWith("content://")) {
                uri = Uri.parse(path)
                mime = context.contentResolver.getType(uri) ?: "*/*"
            } else {
                val f = File(path)
                if (!f.exists()) return false
                val ext = f.extension.lowercase()
                mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
                uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", f)
            }
            val viewIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val chooser = Intent.createChooser(viewIntent, "Open Document With").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(chooser)
            true
        }.getOrDefault(false)
    }

    fun readUriText(uri: Uri, maxBytes: Int = 2 * 1024 * 1024): String? {
        return runCatching {
            context.contentResolver.openInputStream(uri)?.use { ins ->
                val bytes = ins.readBytes()
                if (bytes.size > maxBytes) return null
                String(bytes, Charsets.UTF_8)
            }
        }.getOrNull()
    }

    fun release() {
        stopPlayback()
        stopVoiceNote()
    }
}
