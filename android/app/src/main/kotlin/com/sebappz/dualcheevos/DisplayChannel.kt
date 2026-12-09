// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import android.app.Activity
import android.app.ActivityOptions
import android.content.Intent
import android.hardware.display.DisplayManager
import android.os.Build
import android.view.Display
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Method channel `dualcheevos/displays`, shared by both activities.
 *
 * - `listDisplays` -> list of {id, name, isDefault, width, height}
 * - `currentDisplayId` -> id of the display this activity is on
 * - `launchCompanion` {displayId} -> opens (or moves) the companion on that display
 * - `closeCompanion` -> finishes the companion, if open
 *
 * Note: on the AYN Thor the TOP screen is the default display (id 0) and the
 * bottom screen is a secondary display. Other devices (e.g. AYANEO Pocket DS)
 * do it the other way round, so the app lets the user pick.
 */
object DisplayChannel {
    private const val CHANNEL = "dualcheevos/displays"

    fun register(activity: Activity, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "listDisplays" -> result.success(listDisplays(activity))
                    "currentDisplayId" -> result.success(currentDisplayId(activity))
                    "launchCompanion" -> {
                        val displayId = call.argument<Int>("displayId")
                        if (displayId == null) {
                            result.error("bad_args", "displayId is required", null)
                        } else {
                            launchCompanion(activity, displayId)
                            result.success(null)
                        }
                    }
                    "closeCompanion" -> {
                        CompanionActivity.current?.get()?.finish()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("display_error", e.message, null)
            }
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
        activity.startActivity(intent, options.toBundle())

        // Called from the companion itself (moving to another display): close this one.
        if (existing != null && existing === activity) activity.finish()
    }
}
