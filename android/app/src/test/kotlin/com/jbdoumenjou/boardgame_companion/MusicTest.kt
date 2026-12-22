package com.jbdoumenjou.boardgame_companion

import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class MusicTest {
    private val crashes = CopyOnWriteArrayList<Throwable>()
    private var before: Thread.UncaughtExceptionHandler? = null

    @Before
    fun watchCrashes() {
        before = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { _, e -> crashes.add(e) }
    }

    @After
    fun restore() = Thread.setDefaultUncaughtExceptionHandler(before)

    /** A tune of tiny silent steps. */
    private val silence = { { _: Double -> ShortArray(4) } }

    /** A sink counting what it gets; [onWrite] may fail or stall. */
    private class FakeSink(val onWrite: () -> Unit = {}) : Sink {
        val writes = AtomicInteger()
        val closed = CountDownLatch(1)

        override fun write(pcm: ShortArray) {
            onWrite()
            writes.incrementAndGet()
            Thread.sleep(1)
        }

        override fun close() = closed.countDown()
    }

    /** Waits until [worker] has really ended, so a new start makes a new one. */
    private fun ended(worker: Thread?) {
        worker!!.join(2000)
        assertTrue("the worker ended", !worker.isAlive)
    }

    private fun waitFor(what: String, check: () -> Boolean) {
        val end = System.currentTimeMillis() + 2000
        while (!check()) {
            if (System.currentTimeMillis() > end) throw AssertionError("never: $what")
            Thread.sleep(5)
        }
    }

    @Test
    fun aSpeakerThatFailsToOpenIsSilentThenRetried() {
        val opened = AtomicInteger()
        var worker: Thread? = null
        val music = Music(
            open = {
                worker = Thread.currentThread()
                opened.incrementAndGet()
                throw IllegalStateException("no audio")
            },
            tune = silence,
        )

        music.play(100.0)
        waitFor("a first try") { opened.get() == 1 }
        ended(worker)
        music.play(100.0)
        waitFor("a retry") { opened.get() == 2 }
        Thread.sleep(50)

        assertEquals(emptyList<Throwable>(), crashes)
    }

    @Test
    fun aFailingWriteClosesTheSpeakerWithoutCrashing() {
        val sink = FakeSink { throw IllegalStateException("dead track") }
        val music = Music(open = { sink }, tune = silence)

        music.play(100.0)

        assertTrue("closed", sink.closed.await(2, TimeUnit.SECONDS))
        Thread.sleep(50)
        assertEquals(emptyList<Throwable>(), crashes)
    }

    @Test
    fun stopDoesNotWaitForAStalledWriteAndTheOldLoopNeverPlaysOn() {
        val stall = CountDownLatch(1)
        val stalled = CountDownLatch(1)
        val first = FakeSink {
            stalled.countDown()
            stall.await()
        }
        val second = FakeSink()
        val sinks = ArrayDeque(listOf(first, second))
        val music = Music(open = { synchronized(sinks) { sinks.removeFirst() } }, tune = silence)

        music.play(100.0)
        assertTrue(stalled.await(2, TimeUnit.SECONDS))
        val start = System.nanoTime()
        music.stop()
        val stopping = TimeUnit.NANOSECONDS.toMillis(System.nanoTime() - start)
        assertTrue("stop took $stopping ms", stopping < 50)

        // Resumed at once, while the old write is still stuck.
        music.play(100.0)
        waitFor("the new loop plays") { second.writes.get() > 3 }
        stall.countDown()

        assertTrue("the old loop ends", first.closed.await(2, TimeUnit.SECONDS))
        assertEquals("the old loop's one stuck write only", 1, first.writes.get())
        music.stop()
        assertTrue("the new loop ends", second.closed.await(2, TimeUnit.SECONDS))
    }

    @Test
    fun anErrorCodeFromTheSpeakerStopsTheMusic() {
        written(0)
        written(882)
        // AudioTrack.ERROR_DEAD_OBJECT, ERROR_INVALID_OPERATION.
        for (code in listOf(-6, -3)) {
            try {
                written(code)
                throw AssertionError("$code passed")
            } catch (e: IllegalStateException) {
                assertTrue(e.message!!.contains("$code"))
            }
        }
    }

    @Test
    fun aDeadSpeakerIsClosedThenReopened() {
        val opened = AtomicInteger()
        val sinks = CopyOnWriteArrayList<FakeSink>()
        var worker: Thread? = null
        val music = Music(
            open = {
                worker = Thread.currentThread()
                opened.incrementAndGet()
                // A track whose writes all return ERROR_DEAD_OBJECT.
                FakeSink { written(-6) }.also { sinks.add(it) }
            },
            tune = silence,
        )

        music.play(100.0)
        waitFor("the dead track closed") { sinks.size == 1 && sinks[0].closed.count == 0L }
        ended(worker)
        music.play(100.0)
        waitFor("a new track") { opened.get() == 2 }

        assertEquals(0, sinks[0].writes.get())
        assertEquals(emptyList<Throwable>(), crashes)
    }

    @Test
    fun aNewTempoWhilePlayingKeepsOneSpeaker() {
        val opened = AtomicInteger()
        val sink = FakeSink()
        val music = Music(open = { opened.incrementAndGet(); sink }, tune = silence)

        music.play(100.0)
        music.play(150.0)
        music.play(240.0)
        waitFor("playing") { sink.writes.get() > 3 }
        music.stop()

        assertTrue(sink.closed.await(2, TimeUnit.SECONDS))
        assertEquals(1, opened.get())
    }
}
