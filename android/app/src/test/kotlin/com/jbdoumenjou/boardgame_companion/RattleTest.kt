package com.jbdoumenjou.boardgame_companion

import kotlin.random.Random
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class RattleTest {
    /** A clip counting what it is asked. */
    private class FakeClip : Clip {
        val rates = mutableListOf<Int>()
        var released = 0

        override fun play(rate: Int) {
            rates.add(rate)
        }

        override fun release() {
            released++
        }
    }

    @Test
    fun aClipThatFailsToOpenIsTriedAgainAtTheNextJolt() {
        val clip = FakeClip()
        var opened = 0
        val rattle = Rattle(open = {
            opened++
            if (opened == 1) throw IllegalStateException("write failed: -3")
            clip
        })
        assertThrows(IllegalStateException::class.java) { rattle.play() }
        rattle.play()
        rattle.play()
        assertEquals(2, opened)
        assertEquals(2, clip.rates.size)
    }

    @Test
    fun eachClackIsALittleHigherOrLower() {
        val clip = FakeClip()
        val rattle = Rattle(open = { clip }, random = Random(3))
        repeat(20) { rattle.play() }
        assertTrue(clip.rates.all { it in (RATE * 0.85).toInt()..(RATE * 1.15).toInt() })
        assertTrue(clip.rates.toSet().size > 10)
    }

    @Test
    fun releaseFreesTheClipAndALaterJoltOpensANewOne() {
        val clips = mutableListOf<FakeClip>()
        val rattle = Rattle(open = { FakeClip().also { clips.add(it) } })
        rattle.release() // Nothing to free yet.
        rattle.play()
        rattle.release()
        rattle.play()
        assertEquals(listOf(1, 0), clips.map { it.released })
    }

    @Test
    fun theTickIsFeltWhenTheSoundIsOffOrFails() {
        val ticks = mutableListOf<String>()
        rattleAndTick(sound = false, rattle = { ticks.add("rattle") }, tick = { ticks.add("tick") })
        assertEquals(listOf("tick"), ticks)

        ticks.clear()
        assertThrows(IllegalStateException::class.java) {
            rattleAndTick(sound = true, rattle = { throw IllegalStateException("no speaker") }, tick = { ticks.add("tick") })
        }
        assertEquals(listOf("tick"), ticks)
    }
}
