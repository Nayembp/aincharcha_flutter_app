package com.Ain.charcha

import android.content.Intent
import android.os.Build
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.aincharcha/app_info")
            .setMethodCallHandler { call, result ->
                if (call.method == "getVersion") {
                    try {
                        val pInfo = packageManager.getPackageInfo(packageName, 0)
                        val version = (pInfo.versionName ?: "1.0.2").split("+").first()
                        result.success(version)
                    } catch (e: Exception) {
                        result.success("1.0.2")
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        try {
            startService(Intent(this, TaskKillCleanupService::class.java))
        } catch (_: Exception) {}
    }

    override fun onResume() {
        super.onResume()
        enableHighRefreshRate()
    }

    private fun enableHighRefreshRate() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val display = display ?: return
                val modes = display.supportedModes
                var highestMode = display.mode
                var highestRate = 0f
                for (m in modes) {
                    if (m.refreshRate > highestRate) {
                        highestRate = m.refreshRate
                        highestMode = m
                    }
                }
                val lp = window.attributes
                lp.preferredDisplayModeId = highestMode.modeId
                window.attributes = lp
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val lp = window.attributes
                val display = windowManager.defaultDisplay
                val modes = display.supportedModes
                var highestMode = display.mode
                var highestRate = 0f
                for (m in modes) {
                    if (m.refreshRate > highestRate) {
                        highestRate = m.refreshRate
                        highestMode = m
                    }
                }
                lp.preferredDisplayModeId = highestMode.modeId
                window.attributes = lp
            }
        } catch (_: Exception) {}
    }
}
