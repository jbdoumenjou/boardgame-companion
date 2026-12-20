package com.jbdoumenjou.boardgame_companion

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.random.Random

/**
 * The sand timer's sounds, made here rather than recorded, like on a
 * retro console: a chiptune loop whose tempo the timer raises as the sand
 * runs out, and a jingle with two meows when the time is up. Our own,
 * free of any rights.
 */
class TimerSound {
    private val rate = 22050

    @Volatile private var bpm = 100.0
    @Volatile private var playing = false
    private var thread: Thread? = null

    /** Starts the loop, or changes its tempo while it plays. */
    @Synchronized
    fun music(bpm: Double) {
        this.bpm = bpm.coerceIn(60.0, 240.0)
        if (playing) return
        playing = true
        thread = Thread(::loop).apply { start() }
    }

    @Synchronized
    fun stop() {
        playing = false
        thread?.join(300)
        thread = null
    }

    /**
     * The end of a turn, like a retro Japanese game: a stage-clear jingle,
     * then "nya, nyaa~" in square waves. On the alarm volume, like a ring.
     */
    fun meow() {
        val out = ArrayList<Float>()
        // E5 G5 C6 E6, then a held G6 with a little vibrato.
        for (n in intArrayOf(76, 79, 84, 88)) {
            pulse(out, 0.07, { _, _ -> freq(n) }, { 0.25 }, { t -> 0.9 * (1 - 0.3 * t) })
        }
        pulse(out, 0.22, { _, s -> freq(91) * (1 + 0.02 * sin(2 * PI * 7 * s)) }, { 0.25 }, { t -> 0.9 * (1 - t) })
        rest(out, 0.08)
        nya(out, freq(81), 0.32)
        rest(out, 0.06)
        nya(out, freq(86), 0.5)
        val pcm = ShortArray(out.size) { (out[it] * 30000).toInt().toShort() }
        val track = track(AudioAttributes.USAGE_ALARM, pcm.size * 2, AudioTrack.MODE_STATIC)
        track.write(pcm, 0, pcm.size)
        track.setNotificationMarkerPosition(pcm.size)
        track.setPlaybackPositionUpdateListener(object : AudioTrack.OnPlaybackPositionUpdateListener {
            override fun onMarkerReached(t: AudioTrack) = t.release()
            override fun onPeriodicNotification(t: AudioTrack) {}
        })
        track.play()
    }

    /**
     * A meow on an 8-bit console: the pitch slides up on the "n", then
     * settles with a vibrato on the "yaa~"; the pulse's width plays the
     * mouth, narrow on the "n", square on the open "a".
     */
    private fun nya(out: ArrayList<Float>, base: Double, duration: Double) = pulse(
        out,
        duration,
        { t, s ->
            val bend = if (t < 0.2) 0.7 + 0.4 * (t / 0.2) else 1.1 - 0.25 * ((t - 0.2) / 0.8)
            val vibrato = if (t > 0.4) 0.03 * sin(2 * PI * 8 * s) else 0.0
            base * bend * (1 + vibrato)
        },
        { t -> if (t < 0.15) 0.125 else if (t < 0.45) 0.5 else 0.25 },
        { t -> min(1.0, t / 0.05) * (1 - max(0.0, t - 0.6) / 0.4) },
    )

    /**
     * Appends a pulse wave whose pitch, width and volume follow the time:
     * t from 0 to 1 through the sound, s in seconds. The volume moves in
     * 16 steps, like on old consoles.
     */
    private fun pulse(
        out: ArrayList<Float>,
        duration: Double,
        pitch: (Double, Double) -> Double,
        width: (Double) -> Double,
        volume: (Double) -> Double,
    ) {
        val n = (duration * rate).toInt()
        var phase = 0.0
        for (i in 0 until n) {
            val t = i.toDouble() / n
            phase = (phase + pitch(t, i.toDouble() / rate) / rate) % 1.0
            val level = floor(volume(t) * 15) / 15
            out.add(((if (phase < width(t)) 1 else -1) * level * 0.5).toFloat())
        }
    }

    private fun rest(out: ArrayList<Float>, duration: Double) {
        repeat((duration * rate).toInt()) { out.add(0f) }
    }

    private fun track(usage: Int, bytes: Int, mode: Int): AudioTrack = AudioTrack.Builder()
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .setAudioFormat(
            AudioFormat.Builder()
                .setSampleRate(rate)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build(),
        )
        .setBufferSizeInBytes(bytes)
        .setTransferMode(mode)
        .build()

    // A jaunty tune in A minor pentatonic, one note per eighth; 0 rests.
    private val melody = intArrayOf(
        69, 0, 72, 74, 76, 0, 74, 72, 69, 0, 67, 69, 72, 0, 0, 0,
        69, 0, 72, 74, 76, 79, 76, 74, 72, 74, 72, 67, 69, 0, 0, 0,
    )
    private val bass = intArrayOf(
        45, 0, 57, 0, 45, 0, 57, 0, 41, 0, 53, 0, 43, 0, 55, 0,
        45, 0, 57, 0, 45, 0, 57, 0, 41, 0, 53, 0, 40, 0, 52, 0,
    )

    private fun loop() {
        val minimum = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val track = track(AudioAttributes.USAGE_GAME, max(minimum, rate / 5 * 2), AudioTrack.MODE_STREAM)
        track.play()
        var step = 0
        var lead = 0.0
        var low = 0.0
        while (playing) {
            val n = (rate * 60.0 / bpm / 2).toInt()
            val pcm = ShortArray(n)
            val m = melody[step]
            val b = bass[step]
            for (i in 0 until n) {
                val t = i.toDouble() / rate
                var s = 0.0
                if (m > 0) {
                    lead += freq(m) / rate
                    // A soft square: plucked, fading through the step.
                    s += (if (lead % 1.0 < 0.5) 0.16 else -0.16) * exp(-t * 7)
                }
                if (b > 0) {
                    low += freq(b) / rate
                    s += (4 * abs(low % 1.0 - 0.5) - 1) * 0.28 * exp(-t * 3)
                }
                // A tick on the off-beats.
                if (step % 2 == 1 && t < 0.03) s += (Random.nextDouble() * 2 - 1) * 0.08 * exp(-t * 120)
                pcm[i] = (s.coerceIn(-1.0, 1.0) * 26000).toInt().toShort()
            }
            track.write(pcm, 0, n)
            step = (step + 1) % melody.size
        }
        track.stop()
        track.release()
    }

    private fun freq(note: Int) = 440.0 * 2.0.pow((note - 69) / 12.0)
}
