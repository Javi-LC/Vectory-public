package dev.vectory.vectory_flutter_benchmark

import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "vectory/benchmark_platform",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getPlatformInfo" -> {
                    val metrics = resources.displayMetrics
                    val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                    val batteryTemperature =
                        battery?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, -1)
                            ?.takeIf { it >= 0 }
                            ?.div(10.0)
                    val batteryLevelRaw =
                        battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                    val batteryScale =
                        battery?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
                    val batteryLevel =
                        if (batteryLevelRaw >= 0 && batteryScale > 0) {
                            batteryLevelRaw * 100 / batteryScale
                        } else {
                            null
                        }
                    val batteryPlugged =
                        battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0
                    val powerManager = getSystemService(PowerManager::class.java)
                    val refreshRate =
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            display?.refreshRate
                        } else {
                            @Suppress("DEPRECATION")
                            windowManager.defaultDisplay.refreshRate
                        }
                    result.success(
                        mapOf(
                            "android_manufacturer" to Build.MANUFACTURER,
                            "android_model" to Build.MODEL,
                            "android_device" to Build.DEVICE,
                            "android_release" to Build.VERSION.RELEASE,
                            "android_sdk" to Build.VERSION.SDK_INT,
                            "android_soc_manufacturer" to
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                    Build.SOC_MANUFACTURER
                                } else {
                                    "unknown"
                                },
                            "android_soc_model" to
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                    Build.SOC_MODEL
                                } else {
                                    "unknown"
                                },
                            "native_width_px" to metrics.widthPixels,
                            "native_height_px" to metrics.heightPixels,
                            "native_density_dpi" to metrics.densityDpi,
                            "native_refresh_hz" to refreshRate?.toDouble(),
                            "battery_level_pct" to batteryLevel,
                            "battery_temperature_c" to batteryTemperature,
                            "battery_plugged" to batteryPlugged,
                            "power_save_mode" to powerManager.isPowerSaveMode,
                            "thermal_status" to
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                    powerManager.currentThermalStatus
                                } else {
                                    -1
                                },
                            "window_animation_scale" to
                                Settings.Global.getFloat(
                                    contentResolver,
                                    Settings.Global.WINDOW_ANIMATION_SCALE,
                                    1.0f,
                                ).toDouble(),
                            "transition_animation_scale" to
                                Settings.Global.getFloat(
                                    contentResolver,
                                    Settings.Global.TRANSITION_ANIMATION_SCALE,
                                    1.0f,
                                ).toDouble(),
                            "animator_duration_scale" to
                                Settings.Global.getFloat(
                                    contentResolver,
                                    Settings.Global.ANIMATOR_DURATION_SCALE,
                                    1.0f,
                                ).toDouble(),
                            "renderer_backend" to "unverified",
                        ),
                    )
                }

                "quit" -> {
                    result.success(null)
                    finishAndRemoveTask()
                }

                "report" -> {
                    Log.i("VectoryBenchmark", call.arguments as String)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }
}
