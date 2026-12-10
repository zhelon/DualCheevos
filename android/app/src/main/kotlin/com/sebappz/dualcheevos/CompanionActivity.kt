// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import java.lang.ref.WeakReference

/**
 * Companion screen: runs the Dart entrypoint `companionMain()` (see lib/main.dart).
 *
 * It lives in its own task so it stays visible on the second display while a
 * game or emulator is in front on the other display.
 */
class CompanionActivity : FlutterActivity() {

    override fun getDartEntrypointFunctionName(): String = "companionMain"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        current = WeakReference(this)
        DisplayChannel.notifyCompanionChanged()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        DisplayChannel.register(this, flutterEngine)
        DeviceStatsChannel.register(this, flutterEngine)
        AppsChannel.register(this, flutterEngine)
    }

    override fun onDestroy() {
        if (current?.get() === this) current = null
        super.onDestroy()
        DisplayChannel.notifyCompanionChanged()
    }

    companion object {
        /** The running companion, if any, so it can be moved to another display. */
        var current: WeakReference<CompanionActivity>? = null
    }
}
