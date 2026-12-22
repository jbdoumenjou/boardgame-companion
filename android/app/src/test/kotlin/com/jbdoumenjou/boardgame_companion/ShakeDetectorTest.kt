package com.jbdoumenjou.boardgame_companion

import org.junit.Assert.assertEquals
import org.junit.Test

class ShakeDetectorTest {
    private val still = Triple(0f, 0f, 9.81f)
    private val jolt = Triple(18f, 0f, 9.81f) // about 2.1 g

    /** Feeds [readings] as (time in ms, reading), and gives when it shook. */
    private fun ShakeDetector.feed(vararg readings: Pair<Long, Triple<Float, Float, Float>>) =
        readings.filter { (t, r) -> shaken(r.first, r.second, r.third, t) }.map { it.first }

    @Test
    fun twoJoltsApartAreAShake() {
        assertEquals(listOf(300L), ShakeDetector().feed(0L to jolt, 100L to still, 300L to jolt))
    }

    @Test
    fun aFirmShakeIsEnough() {
        val firm = Triple(15f, 0f, 9.81f) // about 1.8 g
        assertEquals(listOf(300L), ShakeDetector().feed(0L to firm, 100L to still, 300L to firm))
    }

    @Test
    fun aPhoneLyingStillNeverShakes() {
        val readings = (0L..3000L step 20).map { it to still }.toTypedArray()
        assertEquals(emptyList<Long>(), ShakeDetector().feed(*readings))
    }

    @Test
    fun oneLongJoltIsNotAShake() {
        // One long push: strong readings, well past the gap, but one jolt.
        val readings = (0L..400L step 20).map { it to jolt }.toTypedArray()
        assertEquals(emptyList<Long>(), ShakeDetector().feed(*readings))
    }

    @Test
    fun aJoltWaveringAroundTheThresholdIsOneJolt() {
        assertEquals(emptyList<Long>(), ShakeDetector().feed(0L to jolt, 20L to still, 40L to jolt))
    }

    @Test
    fun joltsTooFarApartAreNotAShake() {
        // Picked up, then put down a second later.
        assertEquals(emptyList<Long>(), ShakeDetector().feed(0L to jolt, 100L to still, 900L to jolt))
        // The second jolt can still start a shake of its own.
        assertEquals(
            listOf(1100L),
            ShakeDetector().feed(0L to jolt, 100L to still, 900L to jolt, 1000L to still, 1100L to jolt),
        )
    }

    @Test
    fun aGentleMoveIsNotAJolt() {
        val move = Triple(9f, 0f, 9.81f) // about 1.4 g
        assertEquals(emptyList<Long>(), ShakeDetector().feed(0L to move, 200L to move))
    }

    @Test
    fun aLongShakeRollsOncePerSecond() {
        // A jolt every 300 ms, the force falling back in between.
        val readings = (0L..2400L step 150).map { it to if (it % 300 == 0L) jolt else still }.toTypedArray()
        assertEquals(listOf(300L, 1800L), ShakeDetector().feed(*readings))
    }
}
