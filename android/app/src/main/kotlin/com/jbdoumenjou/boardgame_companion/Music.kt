package com.jbdoumenjou.boardgame_companion

/** Where the music goes: an AudioTrack on the phone, a fake in tests. */
interface Sink {
    /** Plays [pcm]; may block until there is room in the buffer. */
    fun write(pcm: ShortArray)

    fun close()
}

/**
 * Checks what a write to the speaker returned: a negative number is an
 * error code, such as AudioTrack.ERROR_DEAD_OBJECT when the phone's audio
 * restarts. It fails, so the music stops and the next start retries,
 * instead of computing music for a dead track.
 */
fun written(result: Int) {
    if (result < 0) throw IllegalStateException("audio write failed: $result")
}

/**
 * Streams a tune on its own thread, never blocking the caller.
 *
 * Each start gets its own worker and its own stop flag, so a worker still
 * stuck in a write after a stop can never play on beside the next one. If
 * the sound fails, the worker gives up quietly and the next start retries:
 * the timer runs on, silent.
 */
class Music(
    /** Opens where the music goes. */
    private val open: () -> Sink,
    /** A fresh tune: each call gives the next step at the tempo asked. */
    private val tune: () -> (bpm: Double) -> ShortArray,
) {
    @Volatile private var bpm = 100.0
    private var worker: Worker? = null

    /** Starts the tune, or changes its tempo while it plays. */
    @Synchronized
    fun play(bpm: Double) {
        this.bpm = bpm.coerceIn(60.0, 240.0)
        if (worker == null) worker = Worker().also { it.start() }
    }

    /** Stops at the end of the current step, without waiting for it. */
    @Synchronized
    fun stop() {
        worker?.playing = false
        worker = null
    }

    @Synchronized
    private fun finished(done: Worker) {
        if (worker === done) worker = null
    }

    private inner class Worker : Thread("timer-music") {
        @Volatile var playing = true

        override fun run() {
            var sink: Sink? = null
            try {
                sink = open()
                val next = tune()
                while (playing) {
                    val pcm = next(bpm)
                    if (playing) sink.write(pcm)
                }
            } catch (e: RuntimeException) {
                // No sound on this phone now: the timer goes on silently.
            } finally {
                try {
                    sink?.close()
                } catch (e: RuntimeException) {
                    // Already gone.
                }
                finished(this)
            }
        }
    }
}
