package com.lifecache.lifecache_app

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.MediaStore
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.common.sdkinternal.MlKitContext
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.io.File
import java.util.concurrent.TimeUnit

/**
 * 100% On-Device Photo Intelligence (Google ML Kit bundled offline models — zero cloud calls):
 *  - Extracts readable text (OCR) from screenshots, posters, slides, receipts & notes.
 *  - Detects top visual scene labels (e.g. Food, Laptop, Person, Outdoor, Document) from photos.
 */
class PhotoVisionHelper(private val context: Context) {

    @Volatile
    private var mlKitReady = false

    private fun ensureMlKit() {
        if (!mlKitReady) {
            runCatching { MlKitContext.initializeIfNeeded(context.applicationContext) }
            mlKitReady = true
        }
    }

    private val textRecognizer by lazy {
        ensureMlKit()
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    }

    private val imageLabeler by lazy {
        ensureMlKit()
        ImageLabeling.getClient(
            ImageLabelerOptions.Builder()
                .setConfidenceThreshold(0.66f)
                .build()
        )
    }

    fun analyzeMedia(mediaPathOrId: String): Map<String, Any?> {
        val bitmap = decodeScaledBitmap(mediaPathOrId, maxDim = 960) ?: return emptyMap()
        return try {
            ensureMlKit()
            val image = InputImage.fromBitmap(bitmap, 0)

            val ocrRaw = runCatching {
                val res = Tasks.await(textRecognizer.process(image), 4L, TimeUnit.SECONDS)
                res.text
            }.getOrDefault("")

            val ocrClean = ocrRaw
                .replace(Regex("[\\r\\n]+"), " · ")
                .replace(Regex("\\s{2,}"), " ")
                .trim()
                .take(180)

            val labels = runCatching {
                val res = Tasks.await(imageLabeler.process(image), 3L, TimeUnit.SECONDS)
                res.sortedByDescending { it.confidence }
                    .map { it.text.trim() }
                    .filter { it.isNotEmpty() }
                    .distinct()
                    .take(4)
            }.getOrDefault(emptyList())

            mapOf(
                "ocrText" to ocrClean,
                "labels" to labels
            )
        } catch (_: Throwable) {
            emptyMap()
        } finally {
            runCatching { bitmap.recycle() }
        }
    }

    private fun decodeScaledBitmap(mediaPathOrId: String, maxDim: Int): Bitmap? {
        return runCatching {
            val isFile = mediaPathOrId.startsWith("/") || mediaPathOrId.contains("\\")
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            if (isFile) {
                val f = File(mediaPathOrId)
                if (!f.exists()) return null
                BitmapFactory.decodeFile(f.absolutePath, bounds)
            } else {
                val id = mediaPathOrId.toLongOrNull() ?: return null
                val uri: Uri = ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id)
                context.contentResolver.openInputStream(uri)?.use {
                    BitmapFactory.decodeStream(it, null, bounds)
                }
            }
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            while ((bounds.outWidth / sample) > maxDim || (bounds.outHeight / sample) > maxDim) {
                sample *= 2
            }
            val opts = BitmapFactory.Options().apply {
                inSampleSize = sample
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            if (isFile) {
                BitmapFactory.decodeFile(mediaPathOrId, opts)
            } else {
                val id = mediaPathOrId.toLong()
                val uri = ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id)
                context.contentResolver.openInputStream(uri)?.use {
                    BitmapFactory.decodeStream(it, null, opts)
                }
            }
        }.getOrNull()
    }
}
