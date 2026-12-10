// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import android.app.Activity
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Method channel `dualcheevos/apps`: which apps are on screen, so the companion
 * can tell that an emulator is open while RetroAchievements reports nothing.
 *
 * - `hasAccess` -> bool: the user granted usage access (Settings > Usage access).
 * - `openAccessSettings`: opens that settings screen.
 * - `visibleApps` -> package names on screen now, most recent first (empty
 *   without access).
 *
 * Only package names are read, never what an app shows.
 */
object AppsChannel {
    private const val CHANNEL = "dualcheevos/apps"

    /** How far back to look for an app coming to the front. */
    private const val WINDOW_MS = 12L * 60 * 60 * 1000

    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun register(activity: Activity, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasAccess" -> result.success(hasAccess(activity))
                "openAccessSettings" -> {
                    openAccessSettings(activity)
                    result.success(null)
                }
                "visibleApps" -> io.execute {
                    val apps = try {
                        if (hasAccess(activity)) visibleApps(activity) else emptyList()
                    } catch (e: Exception) {
                        emptyList()
                    }
                    main.post { result.success(apps) }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasAccess(context: Context): Boolean {
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun openAccessSettings(activity: Activity) {
        // Some devices open DualCheevos' own entry with the package; others only the list.
        val withPackage = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.parse("package:${activity.packageName}"))
        try {
            activity.startActivity(withPackage)
        } catch (e: ActivityNotFoundException) {
            try {
                activity.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
            } catch (ignored: ActivityNotFoundException) {
            }
        }
    }

    /**
     * Apps whose last activity event is "resumed", or "paused" but not yet
     * stopped (still visible, e.g. on the other screen). Excludes DualCheevos.
     */
    private fun visibleApps(context: Context): List<String> {
        val usage = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val events = usage.queryEvents(now - WINDOW_MS, now)
        val last = HashMap<String, Pair<Int, Long>>()
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            when (event.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED,
                UsageEvents.Event.ACTIVITY_PAUSED,
                STOPPED -> last[event.packageName] = event.eventType to event.timeStamp
            }
        }
        // Before Android 10 there is no "stopped" event and "paused" means in the background.
        val visible = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            setOf(UsageEvents.Event.ACTIVITY_RESUMED, UsageEvents.Event.ACTIVITY_PAUSED)
        } else {
            setOf(UsageEvents.Event.ACTIVITY_RESUMED)
        }
        return last.entries
            .filter { it.key != context.packageName && it.value.first in visible }
            .sortedByDescending { it.value.second }
            .map { it.key }
    }

    /** UsageEvents.Event.ACTIVITY_STOPPED (API 29). */
    private const val STOPPED = 23
}
