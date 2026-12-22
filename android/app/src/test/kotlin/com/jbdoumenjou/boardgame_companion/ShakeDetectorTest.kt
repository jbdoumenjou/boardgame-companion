package com.jbdoumenjou.boardgame_companion

import kotlin.math.abs
import kotlin.random.Random
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ShakeDetectorTest {
    private val still = Triple(0f, 0f, 9.81f)
    private val jolt = Triple(18f, 0f, 9.81f) // about 2.1 g

    /** Feeds [readings] as (time in ms, reading), and gives what was felt when. */
    private fun ShakeDetector.feed(vararg readings: Pair<Long, Triple<Float, Float, Float>>) =
        readings.map { (t, r) -> t to feel(r.first, r.second, r.third, t) }
            .filter { it.second != Motion.NONE }

    /** A reading every 20 ms, as the sensor gives them, with jolts at [jolts]. */
    private fun ShakeDetector.sense(until: Long, vararg jolts: Long) =
        feed(*(0L..until step 20).map { it to if (it in jolts) jolt else still }.toTypedArray())

    @Test
    fun aShakeJoltsThenLandsWhenThePhoneStops() {
        assertEquals(
            listOf(200L to Motion.JOLT, 400L to Motion.JOLT, 600L to Motion.JOLT, 1000L to Motion.STILL),
            ShakeDetector().sense(2000, 0, 200, 400, 600),
        )
    }

    @Test
    fun aFirmShakeIsEnough() {
        val firm = Triple(15f, 0f, 9.81f) // about 1.8 g
        assertEquals(listOf(300L to Motion.JOLT), ShakeDetector().feed(0L to firm, 100L to still, 300L to firm))
    }

    @Test
    fun aPhoneLyingStillNeverShakes() {
        assertEquals(emptyList<Pair<Long, Motion>>(), ShakeDetector().sense(3000))
    }

    @Test
    fun oneLongJoltIsNotAShake() {
        // One long push: strong readings, well past the gap, but one jolt.
        val push = (0L..400L step 20).toList().toLongArray()
        assertEquals(emptyList<Pair<Long, Motion>>(), ShakeDetector().sense(1000, *push))
    }

    @Test
    fun aJoltWaveringAroundTheThresholdIsOneJolt() {
        assertEquals(emptyList<Pair<Long, Motion>>(), ShakeDetector().sense(1000, 0, 40))
    }

    @Test
    fun joltsTooFarApartAreNotAShake() {
        // Picked up, then put down a second later.
        assertEquals(emptyList<Pair<Long, Motion>>(), ShakeDetector().sense(2000, 0, 900))
        // The second jolt can still start a shake of its own.
        assertEquals(
            listOf(1100L to Motion.JOLT, 1500L to Motion.STILL),
            ShakeDetector().sense(2000, 0, 900, 1100),
        )
    }

    @Test
    fun aGentleMoveIsNotAJolt() {
        val move = Triple(9f, 0f, 9.81f) // about 1.4 g
        assertEquals(emptyList<Pair<Long, Motion>>(), ShakeDetector().feed(0L to move, 200L to move))
    }

    @Test
    fun putDownAfterAShakeDoesNotShakeAgain() {
        val felt = ShakeDetector().sense(3000, 0, 200, 2000)
        assertEquals(listOf(200L to Motion.JOLT, 600L to Motion.STILL), felt)
    }

    @Test
    fun aLateJoltDoesNotExtendTheShake() {
        // Quiet for 400 ms at 600: the dice land, and the put-down at 620
        // is only a first jolt.
        assertEquals(
            listOf(200L to Motion.JOLT, 600L to Motion.STILL),
            ShakeDetector().sense(1500, 0, 200, 620),
        )
    }

    @Test
    fun aJoltRightAtTheEndCanStartTheNextShake() {
        assertEquals(
            listOf(200L to Motion.JOLT, 600L to Motion.STILL, 800L to Motion.JOLT, 1200L to Motion.STILL),
            ShakeDetector().sense(1500, 0, 200, 600, 800),
        )
    }

    @Test
    fun aDelayedReadingEndsTheShakeBeforeItsJolt() {
        val felt = ShakeDetector().feed(0L to jolt, 50L to still, 200L to jolt, 250L to still, 700L to jolt)
        assertEquals(listOf(200L to Motion.JOLT, 700L to Motion.STILL), felt)
    }

    @Test
    fun theDetectorTellsWhileItIsShaking() {
        val detector = ShakeDetector()
        detector.sense(300, 0, 200)
        assertTrue(detector.shaking)
        detector.sense(700)
        assertTrue(!detector.shaking)
    }

    @Test
    fun theClacksAreShortLoudAndFadeOut() {
        val pcm = clacks(22050, Random(1))
        assertEquals(22050 * 90 / 1000, pcm.size)
        assertTrue(pcm.take(200).maxOf { abs(it.toInt()) } > 8000)
        assertTrue(pcm.takeLast(20).maxOf { abs(it.toInt()) } < 3000)
    }
}
