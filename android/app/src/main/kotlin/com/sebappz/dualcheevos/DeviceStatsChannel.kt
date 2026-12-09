// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

package com.sebappz.dualcheevos

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Method channel `dualcheevos/stats`: device status for the companion's status bar.
 *
 * - `read` -> map with any of: batteryLevel (0-100), charging (bool), batteryTempC,
 *   cpuTempC, cpuFreqMhz (fastest core right now), gpuFreqMhz, gpuBusy (0-100),
 *   ramUsedMb, ramTotalMb, thermalStatus (PowerManager.THERMAL_STATUS_*).
 *
 * Everything is best effort: a value is left out when the device doesn't let
 * normal apps read it (many /sys files are blocked by SELinux on some phones).
 * Nothing here needs a permission. Reading the frame rate of *another* app
 * (the emulator) is not possible for a normal app, so it isn't here.
 */
object DeviceStatsChannel {
    private const val CHANNEL = "dualcheevos/stats"

    // /sys reads can block for a moment; keep them off the main thread.
    private val io = Executors.newSingleThreadExecutor()

    /** Readable CPU thermal zones, found on the first read. */
    @Volatile
    private var cpuZones: List<File>? = null

    fun register(context: Context, engine: FlutterEngine) {
        val appContext = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "read") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            io.execute {
                val stats = try {
                    read(appContext)
                } catch (e: Exception) {
                    emptyMap<String, Any>()
                }
                android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(stats) }
            }
        }
    }

    // Keys and value types are mirrored in test/device_stats_test.dart: change both together.
    private fun read(context: Context): Map<String, Any> {
        val out = mutableMapOf<String, Any>()

        // Battery: sticky broadcast, no receiver or permission needed.
        context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))?.let { b ->
            val level = b.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = b.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
            if (level >= 0 && scale > 0) out["batteryLevel"] = level * 100 / scale
            val status = b.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
            out["charging"] = status == BatteryManager.BATTERY_STATUS_CHARGING ||
                status == BatteryManager.BATTERY_STATUS_FULL
            val temp = b.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE)
            if (temp != Int.MIN_VALUE) out["batteryTempC"] = temp / 10.0
        }

        cpuTempC()?.let { out["cpuTempC"] = it }
        cpuFreqMhz()?.let { out["cpuFreqMhz"] = it }

        // Adreno GPU (Snapdragon devices such as the AYN Thor).
        readLong("/sys/class/kgsl/kgsl-3d0/gpuclk")?.let { hz -> if (hz > 0) out["gpuFreqMhz"] = (hz / 1_000_000).toInt() }
        readLong("/sys/class/kgsl/kgsl-3d0/gpu_busy_percentage")?.let { if (it in 0..100) out["gpuBusy"] = it.toInt() }

        val am = context.getSystemService(ActivityManager::class.java)
        val mem = ActivityManager.MemoryInfo().also { am.getMemoryInfo(it) }
        if (mem.totalMem > 0) {
            out["ramTotalMb"] = (mem.totalMem / (1024 * 1024)).toInt()
            out["ramUsedMb"] = ((mem.totalMem - mem.availMem) / (1024 * 1024)).toInt()
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val pm = context.getSystemService(PowerManager::class.java)
            out["thermalStatus"] = pm.currentThermalStatus
        }
        return out
    }

    /** Hottest CPU thermal zone, in °C, or null if none can be read. */
    private fun cpuTempC(): Double? {
        val zones = cpuZones ?: findCpuZones().also { cpuZones = it }
        return zones.mapNotNull { f -> readLong(f.path)?.let(::toCelsius) }.maxOrNull()
    }

    private fun findCpuZones(): List<File> {
        val dirs = File("/sys/class/thermal").listFiles { f -> f.name.startsWith("thermal_zone") }
            ?: return emptyList()
        return dirs.mapNotNull { dir ->
            val type = runCatching { File(dir, "type").readText().trim().lowercase() }.getOrNull()
                ?: return@mapNotNull null
            val temp = File(dir, "temp")
            val isCpu = type.startsWith("cpu") || type.contains("cpuss") || type.contains("tsens_tz_sensor")
            if (isCpu && readLong(temp.path)?.let(::toCelsius) != null) temp else null
        }
    }

    /** Thermal zones report millidegrees on most devices, whole degrees on a few. */
    private fun toCelsius(raw: Long): Double? {
        val c = if (raw > 1000) raw / 1000.0 else raw.toDouble()
        return if (c in 1.0..150.0) c else null
    }

    /** Fastest core's current frequency, in MHz. */
    private fun cpuFreqMhz(): Int? {
        val cpus = File("/sys/devices/system/cpu").listFiles { f -> f.name.matches(Regex("cpu\\d+")) }
            ?: return null
        val khz = cpus.mapNotNull { readLong("${it.path}/cpufreq/scaling_cur_freq") }.maxOrNull()
            ?: return null
        // Emulators and some kernels report fake values (0 or 1 kHz): treat them as unknown.
        val mhz = (khz / 1000).toInt()
        return if (mhz >= 100) mhz else null
    }

    private fun readLong(path: String): Long? =
        runCatching { File(path).readText().trim().split(Regex("\\s+")).first().toLong() }.getOrNull()
}
