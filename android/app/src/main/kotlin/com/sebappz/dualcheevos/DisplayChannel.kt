// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import android.app.Activity
import android.app.ActivityOptions
import android.content.Intent
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Display
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Method channel `dualcheevos/displays`, shared by both activities.
 *
 * - `listDisplays` -> list of {id, name, isDefault, width, height}
 * - `currentDisplayId` -> id of the display this activity is on
 * - `launchCompanion` {displayId} -> opens (or moves) the companion on that display and
 *   returns the display it actually landed on (or null if it didn't start in time)
 * - `closeCompanion` -> finishes the companion, if open
 * - `isCompanionOpen` -> whether the companion activity is running
 *
 * The setup screen also receives `companionChanged` {open} when the companion
 * opens or closes, even if it was closed from the other display.
 *
 * Note: on the AYN Thor the TOP screen is the default display (id 0) and the
 * bottom screen is a secondary display. Other devices (e.g. AYANEO Pocket DS)
 * do it the other way round, so the app lets the user pick.
 */
object DisplayChannel {
    private const val CHANNEL = "dualcheevos/displays"
    private const val TAG = "DualCheevos"

    /** How long to wait for the companion to start before reporting where it landed. */
    private const val LANDED_CHECK_MS = 1500L

    /** The setup screen's channel, told when the companion opens or closes. */
    private var homeChannel: MethodChannel? = null

    fun register(activity: Activity, engine: FlutterEngine) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        if (activity !is CompanionActivity) homeChannel = channel
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "listDisplays" -> result.success(listDisplays(activity))
                    "currentDisplayId" -> result.success(currentDisplayId(activity))
                    "launchCompanion" -> {
                        val displayId = call.argument<Int>("displayId")
                        if (displayId == null) {
                            result.error("bad_args", "displayId is required", null)
                        } else {
                            val previous = CompanionActivity.current?.get()
                            launchCompanion(activity, displayId)
                            // Report where Android really put it: some devices ignore
                            // setLaunchDisplayId and open it on the current screen.
                            Handler(Looper.getMainLooper()).postDelayed({
                                // Ignore the old companion, which may not be destroyed yet.
                                val companion = CompanionActivity.current?.get()?.takeIf { it !== previous }
                                val landed = companion?.let { currentDisplayId(it) }
                                Log.i(TAG, "Companion requested on display $displayId, landed on $landed")
                                result.success(landed)
                            }, LANDED_CHECK_MS)
                        }
                    }
                    "closeCompanion" -> {
                        CompanionActivity.current?.get()?.finish()
                        result.success(null)
                    }
                    "isCompanionOpen" -> result.success(isCompanionOpen())
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("display_error", e.message, null)
            }
        }
    }

    /** Forgets the setup screen's channel when its engine goes away. */
    fun unregisterHome() {
        homeChannel = null
    }

    private fun isCompanionOpen(): Boolean =
        CompanionActivity.current?.get()?.isFinishing == false

    /** Called by the companion when it starts or ends. */
    fun notifyCompanionChanged() {
        try {
            homeChannel?.invokeMethod("companionChanged", mapOf("open" to isCompanionOpen()))
        } catch (e: Exception) {
            Log.w(TAG, "Could not tell the setup screen about the companion", e)
        }
    }

    private fun listDisplays(activity: Activity): List<Map<String, Any>> {
        val dm = activity.getSystemService(DisplayManager::class.java)
        return dm.displays.map { d ->
            mapOf(
                "id" to d.displayId,
                "name" to (d.name ?: "Display ${d.displayId}"),
                "isDefault" to (d.displayId == Display.DEFAULT_DISPLAY),
                "width" to d.mode.physicalWidth,
                "height" to d.mode.physicalHeight,
            )
        }
    }

    private fun currentDisplayId(activity: Activity): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display?.displayId ?: Display.DEFAULT_DISPLAY
        } else {
            @Suppress("DEPRECATION")
            activity.windowManager.defaultDisplay.displayId
        }
    }

    private fun launchCompanion(activity: Activity, displayId: Int) {
        // If a companion is already open (maybe on another display), close it first
        // so the new one opens on the requested display.
        val existing = CompanionActivity.current?.get()
        if (existing != null && existing !== activity) existing.finish()

        val intent = Intent(activity, CompanionActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK)
        val options = ActivityOptions.makeBasic().setLaunchDisplayId(displayId)
        Log.i(TAG, "Launching companion on display $displayId from display ${currentDisplayId(activity)}; " +
            "displays: ${listDisplays(activity)}")
        activity.startActivity(intent, options.toBundle())

        // Called from the companion itself (moving to another display): close this one.
        if (existing != null && existing === activity) activity.finish()
    }
}
