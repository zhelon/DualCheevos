// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import android.app.Activity
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Self-update: the installed version, and download + install of a new APK
 * from the project's GitHub releases (the Dart side picks the URL).
 */
object UpdateChannel {
    private const val CHANNEL = "dualcheevos/update"
    private const val TAG = "DualCheevos"
    private const val ALLOWED_PREFIX = "https://github.com/zhelon/DualCheevos/releases/download/"

    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun register(activity: Activity, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "currentVersion" -> {
                    val info = activity.packageManager.getPackageInfo(activity.packageName, 0)
                    result.success(info.versionName)
                }
                "install" -> {
                    val url = call.argument<String>("url")
                    if (url == null || !url.startsWith(ALLOWED_PREFIX) || !url.endsWith(".apk")) {
                        result.error("bad_url", "Not a DualCheevos release APK", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        try {
                            val apk = download(activity, url)
                            main.post {
                                try {
                                    openInstaller(activity, apk)
                                    result.success(null)
                                } catch (e: Exception) {
                                    Log.w(TAG, "Could not open the installer", e)
                                    result.error("install_failed", e.message, null)
                                }
                            }
                        } catch (e: Exception) {
                            Log.w(TAG, "Update download failed", e)
                            main.post { result.error("download_failed", e.message, null) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Downloads to cache/updates/ (shared with the installer through FileProvider). */
    private fun download(activity: Activity, url: String): File {
        val dir = File(activity.cacheDir, "updates").apply { mkdirs() }
        dir.listFiles()?.forEach { it.delete() }
        val target = File(dir, "DualCheevos-update.apk")
        val partial = File(dir, "download.part")

        // GitHub redirects release downloads to its CDN (https to https, followed automatically).
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 15_000
        conn.readTimeout = 30_000
        conn.setRequestProperty("User-Agent", "DualCheevos")
        try {
            if (conn.responseCode != 200) throw IllegalStateException("HTTP ${conn.responseCode}")
            conn.inputStream.use { input -> partial.outputStream().use { input.copyTo(it) } }
        } finally {
            conn.disconnect()
        }
        if (!partial.renameTo(target)) throw IllegalStateException("Could not save the APK")
        return target
    }

    /**
     * Android's installer asks the user to confirm. The first time it also asks
     * to allow installs from DualCheevos.
     */
    private fun openInstaller(activity: Activity, apk: File) {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", apk)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        activity.startActivity(intent)
    }
}
