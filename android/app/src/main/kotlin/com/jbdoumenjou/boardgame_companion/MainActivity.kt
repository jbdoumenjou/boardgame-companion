package com.jbdoumenjou.boardgame_companion

import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val sound by lazy { TimerSound(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The sand timer's sounds and screen lock, see lib/features/timer/alarm.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boardgame_companion/alarm")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "keepAwake" -> {
                            val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                            if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                        }
                        "ring" -> sound.ring()
                        "music" -> sound.music((call.arguments as Number).toDouble())
                        "musicStop" -> sound.stop()
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                } catch (e: RuntimeException) {
                    result.error(call.method, e.message, null)
                }
            }
    }

    // Hidden, the timer stops ticking: so does the music, until the next
    // second shown asks for it again.
    override fun onPause() {
        sound.stop()
        super.onPause()
    }

    override fun onDestroy() {
        sound.stop()
        super.onDestroy()
    }
}
