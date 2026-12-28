package com.jbdoumenjou.boardgame_companion

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val sound by lazy { TimerSound(this) }
    private var shakeChannel: MethodChannel? = null
    private val shake by lazy {
        ShakeSensor(this) { motion ->
            shakeChannel?.invokeMethod(if (motion == Motion.JOLT) "jolt" else "still", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Lets the app tell when a newer release is out, and open its page.
        MethodChannel(messenger, "boardgame_companion/app")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "version" -> result.success(
                        packageManager.getPackageInfo(packageName, 0).versionName,
                    )
                    "open" -> try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                        result.success(null)
                    } catch (e: ActivityNotFoundException) {
                        result.error("no_browser", e.message, null)
                    }
                    else -> result.notImplemented()
                }
            }

        // The sand timer's sounds, and the screen lock, see lib/features/timer/alarm.dart.
        MethodChannel(messenger, "boardgame_companion/alarm")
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

        // Rolling the dice by shaking the phone, see lib/features/dice/shake.dart.
        shakeChannel = MethodChannel(messenger, "boardgame_companion/shake").apply {
            setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "listen" -> shake.listen(true)
                        "stop" -> shake.listen(false)
                        "rattle" -> shake.rattle(sound = call.arguments == true)
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                } catch (e: RuntimeException) {
                    result.error(call.method, e.message, null)
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        shake.shown(true)
    }

    // Hidden, the timer stops ticking: so does the music, until the next
    // second shown asks for it again. The accelerometer rests too.
    override fun onPause() {
        sound.stop()
        shake.shown(false)
        super.onPause()
    }

    override fun onDestroy() {
        sound.stop()
        shake.listen(false)
        shake.release()
        super.onDestroy()
    }
}
