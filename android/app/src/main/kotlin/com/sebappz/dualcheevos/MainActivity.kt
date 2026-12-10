// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Setup screen: runs the default Dart entrypoint `main()`. It can also show the
 * companion in-app (for people who want it on this screen), hence the stats channel.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        DisplayChannel.register(this, flutterEngine)
        DeviceStatsChannel.register(this, flutterEngine)
        AppsChannel.register(this, flutterEngine)
        UpdateChannel.register(this, flutterEngine)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        DisplayChannel.unregisterHome()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
