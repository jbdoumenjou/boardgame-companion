package com.jbdoumenjou.boardgame_companion

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * The sand timer's sounds, made here rather than recorded: a chiptune
 * loop whose tempo the timer raises as the sand runs out, and a chorus
 * of meows, voiced like a cat's, when the time is up. Our own tune, free of any rights.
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

    /** Three cats, one after the other, on the alarm volume. Voicing them
     * takes a moment: off the main thread, so the screen never stutters. */
    fun meow() {
        Thread(::chorus).start()
    }

    private fun chorus() {
        // Start, base pitch, length, and a seed so each cat has its own voice.
        val cats = listOf(
            Triple(0.0, 620.0, 0.75),
            Triple(0.55, 470.0, 0.9),
            Triple(1.2, 820.0, 0.6),
        )
        val length = ((cats.maxOf { it.first + it.third } + 0.1) * voiceRate).toInt()
        val mix = FloatArray(length)
        for ((index, cat) in cats.withIndex()) {
            val (at, pitch, duration) = cat
            val start = (at * voiceRate).toInt()
            val one = meowOf(pitch, duration, Random(index + 1))
            for (i in one.indices) mix[start + i] += one[i]
        }
        val peak = mix.maxOf { abs(it) }.coerceAtLeast(1e-6f)
        val pcm = ShortArray(length) { (mix[it] / peak * 0.9f * 32000).toInt().toShort() }
        val track = track(AudioAttributes.USAGE_ALARM, pcm.size * 2, AudioTrack.MODE_STATIC, voiceRate)
        track.write(pcm, 0, pcm.size)
        track.setNotificationMarkerPosition(pcm.size)
        track.setPlaybackPositionUpdateListener(object : AudioTrack.OnPlaybackPositionUpdateListener {
            override fun onMarkerReached(t: AudioTrack) = t.release()
            override fun onPeriodicNotification(t: AudioTrack) {}
        })
        track.play()
    }

    private val voiceRate = 44100

    /** The mouth over a meow: time, first and second resonance, loudness. */
    private val mouth = arrayOf(
        doubleArrayOf(0.0, 350.0, 1100.0, 0.25), // m, closed
        doubleArrayOf(0.12, 500.0, 1500.0, 0.6),
        doubleArrayOf(0.32, 900.0, 2300.0, 1.0), // i
        doubleArrayOf(0.55, 1250.0, 1900.0, 1.0), // a, wide open
        doubleArrayOf(0.8, 750.0, 1200.0, 0.7), // ou
        doubleArrayOf(1.0, 450.0, 900.0, 0.0),
    )

    private fun mouthAt(t: Double): DoubleArray {
        for (k in 1 until mouth.size) {
            val a = mouth[k - 1]
            val b = mouth[k]
            if (t <= b[0]) {
                val u = 0.5 - 0.5 * cos(PI * (t - a[0]) / (b[0] - a[0]))
                return DoubleArray(3) { a[it + 1] + (b[it + 1] - a[it + 1]) * u }
            }
        }
        return mouth.last().copyOfRange(1, 4)
    }

    /** Up to a peak a third in, then down further than it started. */
    private fun pitchAt(t: Double) =
        if (t < 0.35) 0.85 + 0.3 * sin(PI / 2 * t / 0.35)
        else 1.15 - 0.45 * ((t - 0.35) / 0.65).pow(1.3)

    /**
     * A voice, like a cat's: a buzz rich in harmonics, shaped by a mouth
     * that opens ("mi-a") then closes ("ou"), with a little vibrato,
     * unsteadiness and breath.
     */
    private fun meowOf(base: Double, duration: Double, random: Random): FloatArray {
        val n = (duration * voiceRate).toInt()
        val out = FloatArray(n)
        var phase = 0.0
        var jitter = 0.0
        var shape = mouthAt(0.0)
        var gains = DoubleArray(0)
        for (i in 0 until n) {
            val t = i.toDouble() / n
            if (i % 64 == 0) {
                jitter += ((random.nextDouble() * 2 - 1) * 0.01 - jitter) * 0.3
                shape = mouthAt(t)
            }
            val f0 = base * pitchAt(t) * (1 + 0.015 * sin(2 * PI * 5.5 * i / voiceRate) + jitter)
            phase += 2 * PI * f0 / voiceRate
            if (i % 64 == 0) {
                val count = min(24, (9000 / f0).toInt())
                gains = DoubleArray(count) {
                    val f = (it + 1) * f0
                    val g = 1 / (1 + ((f - shape[0]) / 180).pow(2)) +
                        0.6 / (1 + ((f - shape[1]) / 260).pow(2)) + 0.05
                    g / sqrt(it + 1.0)
                }
            }
            var s = 0.0
            for (k in gains.indices) s += gains[k] * sin((k + 1) * phase)
            s += (random.nextDouble() * 2 - 1) * 0.04
            val attack = min(1.0, i / (0.015 * voiceRate))
            out[i] = (s * shape[2] * attack * 0.22).toFloat()
        }
        return out
    }

    private fun track(usage: Int, bytes: Int, mode: Int, sampleRate: Int = rate): AudioTrack = AudioTrack.Builder()
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .setAudioFormat(
            AudioFormat.Builder()
                .setSampleRate(sampleRate)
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
