package com.imagetopdf.maker

import android.content.ContentValues
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.imagetopdf.maker/downloads"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "savePdf") {
                    val sourcePath = call.argument<String>("sourcePath")
                    val fileName = call.argument<String>("fileName")
                    if (sourcePath.isNullOrEmpty() || fileName.isNullOrEmpty()) {
                        result.error("invalid_args", "sourcePath and fileName are required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val saved = saveToDownloads(File(sourcePath), fileName)
                        if (saved == null) {
                            result.error("save_failed", "Unable to save file", null)
                        } else {
                            result.success(saved)
                        }
                    } catch (e: Exception) {
                        result.error("save_failed", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun sanitize(name: String): String =
        name.replace(Regex("[\\\\/:*?\"<>|]"), "_").trim().ifEmpty { "document.pdf" }

    @Suppress("DEPRECATION")
    private fun saveToDownloads(source: File, rawName: String): String? {
        if (!source.exists()) return null
        val fileName = sanitize(rawName)
        val relativeDir = Environment.DIRECTORY_DOWNLOADS + "/" + "PDFMaker"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                put(MediaStore.Downloads.RELATIVE_PATH, relativeDir)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val collection = MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val item = resolver.insert(collection, values) ?: return null
            try {
                val out = resolver.openOutputStream(item) ?: throw IllegalStateException("openOutputStream failed")
                out.use { stream ->
                    source.inputStream().use { input -> input.copyTo(stream) }
                }
            } catch (e: Exception) {
                resolver.delete(item, null, null)
                throw e
            }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(item, values, null, null)
            return "Download/PDFMaker/$fileName"
        } else {
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "PDFMaker",
            )
            if (!dir.exists()) dir.mkdirs()
            var target = File(dir, fileName)
            var index = 1
            while (target.exists()) {
                val base = fileName.substringBeforeLast(".pdf", fileName)
                target = File(dir, "${base} ($index).pdf")
                index++
            }
            source.inputStream().use { input ->
                FileOutputStream(target).use { out -> input.copyTo(out) }
            }
            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(target.absolutePath),
                arrayOf("application/pdf"),
                null,
            )
            return target.absolutePath
        }
    }
}
