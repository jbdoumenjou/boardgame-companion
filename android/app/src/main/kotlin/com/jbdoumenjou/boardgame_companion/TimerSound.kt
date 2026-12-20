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
import kotlin.random.Random

/**
 * The sand timer's sounds, made here rather than recorded: a chiptune
 * loop whose tempo the timer raises as the sand runs out, and a cartoon
 * meow when the time is up. Our own, free of any rights.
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
     * The end of a turn, like a cartoon cat: a rolling "mrrp?" rising like
     * a question, then a long "miiiaaou" whose pitch arches, from a
     * stretched "i" to a wide "aou", with a little 8-bit grain. Made off
     * the main thread, played on the alarm volume like a ring.
     */
    fun meow() {
        Thread(::cartoon).start()
    }

    private fun cartoon() {
        val out = ArrayList<Float>()
        voice(
            out, 0.28,
            pitch = { t, _ -> 380 * (0.9 + 0.35 * t * t) },
            mouth = { t -> between(arrayOf(doubleArrayOf(0.0, 400.0, 1000.0), doubleArrayOf(1.0, 700.0, 1600.0)), t) },
            loud = { t -> min(1.0, t / 0.08) * min(1.0, (1 - t) / 0.15) },
            trill = 0.8,
            random = Random(1),
        )
        rest(out, 0.12)
        voice(
            out, 1.0,
            pitch = { t, s ->
                val arch = 0.85 + 0.35 * sin(PI * min(1.0, t / 0.75)) - 0.1 * max(0.0, t - 0.75) / 0.25
                470 * arch * (1 + 0.025 * sin(2 * PI * 6 * s) * sin(PI * t))
            },
            mouth = { t ->
                between(
                    arrayOf(
                        doubleArrayOf(0.0, 350.0, 1300.0),
                        doubleArrayOf(0.2, 450.0, 2600.0), // i
                        doubleArrayOf(0.5, 1100.0, 1700.0), // a
                        doubleArrayOf(0.8, 750.0, 1000.0), // ou
                        doubleArrayOf(1.0, 450.0, 800.0),
                    ),
                    t,
                )
            },
            loud = { t -> min(1.0, t / 0.06) * (1 - max(0.0, t - 0.7) / 0.3) },
            random = Random(2),
        )
        val peak = out.maxOf { abs(it) }.coerceAtLeast(1e-6f)
        // A little 8-bit grain: 64 levels.
        val pcm = ShortArray(out.size) { (Math.round(out[it] / peak * 0.9f * 32) / 32f * 32000).toInt().toShort() }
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
     * A cat's voice: harmonics shaped by two mouth resonances that move.
     * [pitch] in Hz and [mouth] (two resonances) and [loud] follow t, from
     * 0 to 1 through the sound, s in seconds. [trill] rolls the throat,
     * for a "mrrp".
     */
    private fun voice(
        out: ArrayList<Float>,
        duration: Double,
        pitch: (Double, Double) -> Double,
        mouth: (Double) -> DoubleArray,
        loud: (Double) -> Double,
        trill: Double = 0.0,
        random: Random,
    ) {
        val n = (duration * rate).toInt()
        var phase = 0.0
        var gains = DoubleArray(0)
        for (i in 0 until n) {
            val t = i.toDouble() / n
            val s = i.toDouble() / rate
            val f0 = pitch(t, s)
            phase += 2 * PI * f0 / rate
            if (i % 32 == 0) {
                val (f1, f2) = mouth(t)
                gains = DoubleArray(min(20, (8000 / f0).toInt())) {
                    val f = (it + 1) * f0
                    (1 / (1 + ((f - f1) / 200).pow(2)) + 0.7 / (1 + ((f - f2) / 300).pow(2)) + 0.03) /
                        (it + 1.0).pow(0.4)
                }
            }
            var v = 0.0
            for (k in gains.indices) v += gains[k] * sin((k + 1) * phase)
            v += (random.nextDouble() * 2 - 1) * 0.03
            val flutter = 1 - trill * (0.5 + 0.5 * sin(2 * PI * 28 * s))
            out.add((v * loud(t) * flutter * 0.25).toFloat())
        }
    }

    /** Smoothly between keyframes of (time, values...). */
    private fun between(keys: Array<DoubleArray>, t: Double): DoubleArray {
        for (k in 1 until keys.size) {
            val a = keys[k - 1]
            val b = keys[k]
            if (t <= b[0]) {
                val u = 0.5 - 0.5 * cos(PI * (t - a[0]) / (b[0] - a[0]))
                return DoubleArray(a.size - 1) { a[it + 1] + (b[it + 1] - a[it + 1]) * u }
            }
        }
        return keys.last().copyOfRange(1, keys.last().size)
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
