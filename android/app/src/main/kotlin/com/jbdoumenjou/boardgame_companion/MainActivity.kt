package com.jbdoumenjou.boardgame_companion

import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The sand timer's ring and screen lock, see lib/features/timer/alarm.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boardgame_companion/alarm")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepAwake" -> {
                        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                        result.success(null)
                    }
                    "ring" -> {
                        try {
                            val tone = ToneGenerator(AudioManager.STREAM_ALARM, 90)
                            tone.startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 1500)
                            Handler(Looper.getMainLooper()).postDelayed({ tone.release() }, 2000)
                            result.success(null)
                        } catch (e: RuntimeException) {
                            result.error("ring", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
