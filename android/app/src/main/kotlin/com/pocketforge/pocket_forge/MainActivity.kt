package com.pocketforge.pocket_forge

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedInputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.pocketforge/platform"
    private val ioExecutor = Executors.newCachedThreadPool()
    private var platformChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        platformChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasAllFilesPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        result.success(Environment.isExternalStorageManager())
                    } else {
                        result.success(true)
                    }
                }

                "requestAllFilesPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            val fallback = Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION)
                            startActivity(fallback)
                            result.success(true)
                        }
                    } else {
                        result.success(true)
                    }
                }

                "openFolder" -> {
                    val path = call.argument<String>("path") ?: ""
                    result.success(openFolderInFileManager(path))
                }

                "installApk" -> {
                    val path = call.argument<String>("path") ?: ""
                    result.success(installApkFile(path))
                }

                "canRequestPackageInstalls" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        result.success(packageManager.canRequestPackageInstalls())
                    } else {
                        result.success(true)
                    }
                }

                "requestInstallPackagesPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.success(true)
                    }
                }

                "openUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    result.success(openExternalUrl(url))
                }

                "nativeHttpGet" -> {
                    val url = call.argument<String>("url") ?: ""
                    val accept = call.argument<String>("accept") ?: "application/json"
                    val userAgent = call.argument<String>("userAgent") ?: "PocketForge-Studio"
                    ioExecutor.execute {
                        val map = performNativeHttpGet(url, accept, userAgent)
                        runOnUiThread { result.success(map) }
                    }
                }

                "nativeDownloadFile" -> {
                    val url = call.argument<String>("url") ?: ""
                    val destPath = call.argument<String>("destPath") ?: ""
                    val userAgent = call.argument<String>("userAgent") ?: "PocketForge-Studio"
                    ioExecutor.execute {
                        val map = performNativeDownload(url, destPath, userAgent)
                        runOnUiThread { result.success(map) }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * Opens an HTTP(S) connection using Android's native networking stack
     * (respects system Wi-Fi Proxy, VPN, Private DNS, and IPv4/IPv6 dual-stack)
     * and manually follows cross-host redirects (e.g. github.com -> raw.githubusercontent.com).
     */
    private fun openWithRedirects(
        startUrl: String,
        accept: String,
        userAgent: String,
        connectTimeoutMs: Int,
        readTimeoutMs: Int
    ): HttpURLConnection {
        var currentUrl = startUrl
        var redirects = 0
        while (redirects < 6) {
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                instanceFollowRedirects = false
                connectTimeout = connectTimeoutMs
                readTimeout = readTimeoutMs
                useCaches = false
                setRequestProperty("Accept", accept)
                setRequestProperty("User-Agent", userAgent)
                setRequestProperty("Cache-Control", "no-cache")
            }
            val code = conn.responseCode
            if (code in 300..399) {
                val loc = conn.getHeaderField("Location")
                conn.disconnect()
                if (loc.isNullOrBlank()) {
                    throw IllegalStateException("Redirect $code without Location")
                }
                currentUrl = URL(URL(currentUrl), loc).toString()
                redirects++
                continue
            }
            return conn
        }
        throw IllegalStateException("Too many redirects")
    }

    private fun performNativeHttpGet(
        urlStr: String,
        accept: String,
        userAgent: String
    ): Map<String, Any?> {
        var conn: HttpURLConnection? = null
        return try {
            conn = openWithRedirects(urlStr, accept, userAgent, 10_000, 12_000)
            val code = conn.responseCode
            if (code == HttpURLConnection.HTTP_OK) {
                val body = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                mapOf("statusCode" to code, "body" to body, "error" to null)
            } else {
                mapOf("statusCode" to code, "body" to null, "error" to "HTTP $code")
            }
        } catch (e: Exception) {
            val msg = "${e.javaClass.simpleName}: ${e.message ?: "error"}"
            mapOf("statusCode" to -1, "body" to null, "error" to msg)
        } finally {
            conn?.disconnect()
        }
    }

    private fun performNativeDownload(
        urlStr: String,
        destPath: String,
        userAgent: String
    ): Map<String, Any?> {
        var conn: HttpURLConnection? = null
        return try {
            conn = openWithRedirects(urlStr, "*/*", userAgent, 20_000, 60_000)
            val code = conn.responseCode
            if (code != HttpURLConnection.HTTP_OK) {
                return mapOf("ok" to false, "error" to "HTTP $code")
            }
            val total = conn.contentLengthLong
            val outFile = File(destPath)
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()

            var received = 0L
            var lastReportedPct = -1
            BufferedInputStream(conn.inputStream, 32 * 1024).use { input ->
                FileOutputStream(outFile).use { output ->
                    val buf = ByteArray(32 * 1024)
                    while (true) {
                        val read = input.read(buf)
                        if (read == -1) break
                        output.write(buf, 0, read)
                        received += read
                        if (total > 0L) {
                            val pct = ((received * 100L) / total).toInt().coerceIn(0, 100)
                            if (pct != lastReportedPct) {
                                lastReportedPct = pct
                                val progress = pct / 100.0
                                runOnUiThread {
                                    platformChannel?.invokeMethod("downloadProgress", progress)
                                }
                            }
                        }
                    }
                    output.flush()
                }
            }
            mapOf("ok" to true, "bytes" to received, "error" to null)
        } catch (e: Exception) {
            val msg = "${e.javaClass.simpleName}: ${e.message ?: "error"}"
            mapOf("ok" to false, "error" to msg)
        } finally {
            conn?.disconnect()
        }
    }

    private fun openExternalUrl(url: String): Boolean {
        if (url.isBlank()) return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openFolderInFileManager(path: String): Boolean {
        val dir = File(path)
        if (!dir.exists()) dir.mkdirs()

        // Try DocumentsUI URI for /storage/emulated/0/... so standard Android Files opens directly inside the folder
        val extRoot = Environment.getExternalStorageDirectory().absolutePath
        if (path.startsWith(extRoot)) {
            val rel = path.removePrefix(extRoot).trimStart('/')
            val docUri = Uri.parse(
                "content://com.android.externalstorage.documents/document/primary%3A${Uri.encode(rel)}"
            )
            try {
                val intent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(docUri, DocumentsContract.Document.MIME_TYPE_DIR)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                return true
            } catch (_: Exception) {
            }
        }

        // Fallback 1: resource/folder intent (works on Xiaomi, Samsung, ZArchiver, Solid Explorer)
        try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", dir)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "resource/folder")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            return true
        } catch (_: Exception) {
        }

        // Fallback 2: open Android Downloads / Files root
        return try {
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(
                    Uri.parse("content://com.android.externalstorage.documents/root/primary"),
                    "vnd.android.document/root"
                )
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun installApkFile(apkPath: String): Boolean {
        val file = File(apkPath)
        if (!file.exists() || file.length() < 100_000L) return false
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
