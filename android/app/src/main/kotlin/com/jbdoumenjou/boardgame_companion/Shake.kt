package com.jbdoumenjou.boardgame_companion

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import kotlin.math.sqrt

/** What the dice cup feels. */
enum class Motion { NONE, JOLT, STILL }

/**
 * The phone as a dice cup. Two jolts of at least [threshold] g, [gap] to
 * [window] ms apart, start a shake: a phone picked up, put down or passed
 * around gives one jolt, or two too far apart. While shaking, every jolt
 * is a [Motion.JOLT]; [still] ms without one, the shake is over and the
 * dice land: [Motion.STILL].
 */
class ShakeDetector(
    private val threshold: Double = 2.0,
    private val gap: Long = 100,
    private val window: Long = 500,
    private val still: Long = 400,
) {
    private var lastJolt: Long? = null
    private var calm = true

    var shaking = false
        private set

    /** Takes one reading of the accelerometer, in m/s², at [now] ms. */
    fun feel(x: Float, y: Float, z: Float, now: Long): Motion {
        val g = sqrt((x * x + y * y + z * z).toDouble()) / 9.81
        val last = lastJolt
        // A jolt is a rise above the threshold: one long push is one jolt,
        // and a rise this close to the last is the same jolt, wavering.
        val rise = calm && g >= threshold
        calm = g < threshold
        if (rise && (last == null || now - last >= gap)) {
            lastJolt = now
            if (shaking || (last != null && now - last <= window)) {
                shaking = true
                return Motion.JOLT
            }
            return Motion.NONE
        }
        if (shaking && last != null && now - last > still) {
            shaking = false
            lastJolt = null
            return Motion.STILL
        }
        return Motion.NONE
    }
}

/**
 * The accelerometer, read only while the dice ask for it and the app is
 * in front, so it costs nothing elsewhere; the rattle of the dice and a
 * tick at each jolt. See lib/features/dice/shake.dart.
 */
class ShakeSensor(private val context: Context, private val felt: (Motion) -> Unit) :
    SensorEventListener {
    private val manager = context.getSystemService(SensorManager::class.java)
    private var detector = ShakeDetector()
    private var wanted = false
    private var shown = false
    private val rattle by lazy { Rattle() }

    fun listen(on: Boolean) {
        wanted = on
        update()
    }

    fun shown(on: Boolean) {
        shown = on
        update()
    }

    private fun update() {
        val sensor = manager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
        manager.unregisterListener(this)
        // Hidden mid-shake: the dice land rather than tumble forever.
        if (detector.shaking) felt(Motion.STILL)
        detector = ShakeDetector()
        if (wanted && shown) manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_GAME)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val (x, y, z) = event.values
        val motion = detector.feel(x, y, z, event.timestamp / 1_000_000)
        if (motion != Motion.NONE) felt(motion)
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {}

    /**
     * Dice knocking in the cup, unless the [sound] is off or the phone is
     * on silent or vibrate, and a tick the shaking hand feels.
     */
    fun rattle(sound: Boolean) {
        val ringer = context.getSystemService(AudioManager::class.java)?.ringerMode
        if (sound && ringer == AudioManager.RINGER_MODE_NORMAL) rattle.play()
        vibrate(30)
    }

    fun release() = rattle.release()

    @Suppress("DEPRECATION")
    private fun vibrate(ms: Long) {
        val vibrator = context.getSystemService(Vibrator::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            vibrator.vibrate(ms)
        }
    }
}
