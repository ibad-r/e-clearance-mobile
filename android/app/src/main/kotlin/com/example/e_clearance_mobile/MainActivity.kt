package com.example.e_clearance_mobile

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "e_clearance_mobile/certificates"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                val bytes = call.argument<ByteArray>("bytes")
                val rawName = call.argument<String>("filename") ?: "clearance-certificate.pdf"
                if (bytes == null || bytes.isEmpty()) {
                    result.error("INVALID_ARGS", "Certificate PDF bytes are missing.", null)
                    return@setMethodCallHandler
                }
                val safeName = sanitizeFilename(rawName)
                when (call.method) {
                    "openPdf" -> handleOpenPdf(bytes, safeName, result)
                    "sharePdf" -> handleSharePdf(bytes, safeName, result)
                    "savePdfToDownloads" -> handleSaveToDownloads(bytes, safeName, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun sanitizeFilename(raw: String): String {
        val cleaned = raw.replace(Regex("[^a-zA-Z0-9._-]"), "-")
        val base = if (cleaned.isEmpty()) "clearance-certificate.pdf" else cleaned
        return if (base.lowercase().endsWith(".pdf")) base else "$base.pdf"
    }

    private fun writeCachePdf(bytes: ByteArray, filename: String): File {
        val dir = File(cacheDir, "certificates")
        if (!dir.exists()) dir.mkdirs()
        val file = File(dir, filename)
        file.writeBytes(bytes)
        return file
    }

    private fun uriForFile(file: File): Uri {
        return FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
    }

    private fun handleOpenPdf(bytes: ByteArray, filename: String, result: MethodChannel.Result) {
        try {
            val file = writeCachePdf(bytes, filename)
            val uri = uriForFile(file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/pdf")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            result.error(
                "NO_PDF_VIEWER",
                "No PDF viewer app is installed on this device. Use Save to Downloads or Share instead.",
                null,
            )
        } catch (e: Exception) {
            result.error("OPEN_FAILED", e.message ?: "Could not open the PDF file.", null)
        }
    }

    private fun handleSharePdf(bytes: ByteArray, filename: String, result: MethodChannel.Result) {
        try {
            val file = writeCachePdf(bytes, filename)
            val uri = uriForFile(file)
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, "Clearance Certificate")
                clipData = ClipData.newRawUri("Clearance Certificate", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, "Share Clearance Certificate")
            startActivity(chooser)
            result.success(true)
        } catch (e: Exception) {
            result.error("SHARE_FAILED", e.message ?: "Could not open the share sheet.", null)
        }
    }

    private fun handleSaveToDownloads(
        bytes: ByteArray,
        filename: String,
        result: MethodChannel.Result,
    ) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, filename)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
                val resolver = contentResolver
                val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("Could not create file in Downloads.")
                try {
                    resolver.openOutputStream(uri)?.use { out ->
                        out.write(bytes)
                        out.flush()
                    } ?: throw IllegalStateException("Could not write PDF to Downloads.")
                    val done = ContentValues().apply {
                        put(MediaStore.Downloads.IS_PENDING, 0)
                    }
                    resolver.update(uri, done, null, null)
                } catch (writeError: Exception) {
                    resolver.delete(uri, null, null)
                    throw writeError
                }
                result.success("Downloads/$filename")
            } else {
                val docsDir = getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS)
                    ?: File(filesDir, "certificates")
                if (!docsDir.exists()) docsDir.mkdirs()
                val outFile = File(docsDir, filename)
                outFile.writeBytes(bytes)
                result.success(outFile.absolutePath)
            }
        } catch (e: Exception) {
            result.error("SAVE_FAILED", e.message ?: "Could not save certificate to Downloads.", null)
        }
    }
}
