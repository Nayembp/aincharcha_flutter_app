package com.Ain.charcha

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity

class MainActivity : AudioServiceActivity() {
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
