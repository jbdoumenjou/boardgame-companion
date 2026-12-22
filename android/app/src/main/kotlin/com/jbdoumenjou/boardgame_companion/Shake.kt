package com.jbdoumenjou.boardgame_companion

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import kotlin.math.sqrt

/**
 * Tells a shake from a phone picked up, put down or passed around: two
 * jolts of at least [threshold] g, [gap] to [window] ms apart, then
 * nothing for [rest] ms so that one shake rolls once. A jolt starts when
 * the force rises above the threshold, and lasts until it falls back.
 */
class ShakeDetector(
    private val threshold: Double = 2.0,
    private val gap: Long = 100,
    private val window: Long = 500,
    private val rest: Long = 1000,
) {
    /** When the first jolt of a shake was felt, if one is pending. */
    private var firstJolt: Long? = null
    private var lastShake: Long? = null

    /** A jolt is a rise above the threshold: one long push is one jolt. */
    private var calm = true

    /** Takes one reading of the accelerometer, in m/s², at [now] ms. */
    fun shaken(x: Float, y: Float, z: Float, now: Long): Boolean {
        val g = sqrt((x * x + y * y + z * z).toDouble()) / 9.81
        val rise = calm && g >= threshold
        calm = g < threshold
        if (!rise) return false
        lastShake?.let { if (now - it < rest) return false }
        val first = firstJolt
        if (first == null || now - first > window) {
            firstJolt = now
            return false
        }
        // A rise this close to the last is the same jolt, wavering.
        if (now - first < gap) return false
        firstJolt = null
        lastShake = now
        return true
    }
}

/**
 * The accelerometer, read only while the dice ask for it and the app is
 * in front, so it costs nothing elsewhere. See lib/features/dice/shake.dart.
 */
class ShakeSensor(private val context: Context, private val shaken: () -> Unit) :
    SensorEventListener {
    private val manager = context.getSystemService(SensorManager::class.java)
    private var detector = ShakeDetector()
    private var wanted = false
    private var shown = false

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
        detector = ShakeDetector()
        if (wanted && shown) manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_GAME)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val (x, y, z) = event.values
        if (detector.shaken(x, y, z, event.timestamp / 1_000_000)) shaken()
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {}

    /** A short buzz, felt in a shaking hand where a haptic tick is not. */
    @Suppress("DEPRECATION")
    fun buzz() {
        val vibrator = context.getSystemService(Vibrator::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(80, VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            vibrator.vibrate(80)
        }
    }
}
