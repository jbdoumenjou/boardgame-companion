package com.jbdoumenjou.boardgame_companion

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.random.Random

/**
 * The sand timer's sounds, made here rather than recorded: a chiptune
 * loop whose tempo the timer raises as the sand runs out, and a chorus
 * of meows when the time is up. Our own tune, free of any rights.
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

    /** Three cats, one after the other, on the alarm volume. */
    fun meow() {
        val cats = listOf(Triple(0.0, 700.0, 0.55), Triple(0.4, 520.0, 0.7), Triple(0.85, 880.0, 0.5))
        val length = ((cats.maxOf { it.first + it.third } + 0.1) * rate).toInt()
        val mix = FloatArray(length)
        for ((at, pitch, duration) in cats) {
            val start = (at * rate).toInt()
            val one = meowOf(pitch, duration)
            for (i in one.indices) mix[start + i] += one[i]
        }
        val pcm = ShortArray(length) { (mix[it].coerceIn(-1f, 1f) * 30000).toInt().toShort() }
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
     * "Mi-aou": the pitch rises then falls, and the sound brightens as
     * the mouth opens, then darkens as it closes.
     */
    private fun meowOf(pitch: Double, duration: Double): FloatArray {
        val n = (duration * rate).toInt()
        val out = FloatArray(n)
        var phase = 0.0
        for (i in 0 until n) {
            val t = i.toDouble() / n
            val f = pitch * when {
                t < 0.3 -> 0.8 + 0.45 * (t / 0.3)
                else -> 1.25 - 0.6 * ((t - 0.3) / 0.7)
            }
            phase += 2 * PI * f / rate
            val open = sin(PI * min(1.0, t * 1.4))
            var s = 0.0
            for (k in 1..8) s += sin(k * phase) * exp(-k / (0.6 + 3.5 * open)) / k.toDouble().pow(0.3)
            val envelope = min(1.0, i / (0.03 * rate)) * min(1.0, (n - i) / (0.08 * rate))
            out[i] = (s * 0.35 * envelope).toFloat()
        }
        return out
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
