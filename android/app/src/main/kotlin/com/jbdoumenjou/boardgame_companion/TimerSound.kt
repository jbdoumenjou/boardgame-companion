package com.jbdoumenjou.boardgame_companion

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaPlayer
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.pow
import kotlin.random.Random

/**
 * The sand timer's sounds: a chiptune loop, our own tune made here, whose
 * tempo the timer raises as the sand runs out; and a snail phone's ring
 * when the time is up.
 */
class TimerSound(private val context: Context) {
    private val rate = 22050

    private val loop = Music(open = ::speaker, tune = ::chiptune)

    /** Starts the loop, or changes its tempo while it plays. */
    fun music(bpm: Double) = loop.play(bpm)

    fun stop() = loop.stop()

    /**
     * The end of a turn, like a snail phone in a pirate cartoon: two rings
     * of "purupurupuru", voiced by the app's author, then a "gacha!" made
     * here, the receiver picked up (res/raw/ring.wav). On the alarm
     * volume, like a ring.
     */
    fun ring() {
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val player = MediaPlayer.create(context, R.raw.ring, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE)
            ?: return
        player.setOnCompletionListener { it.release() }
        player.start()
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

    /** The phone's speaker, on the game volume. */
    private fun speaker(): Sink {
        val minimum = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val track = track(AudioAttributes.USAGE_GAME, max(minimum, rate / 5 * 2), AudioTrack.MODE_STREAM)
        try {
            track.play()
        } catch (e: IllegalStateException) {
            track.release()
            throw e
        }
        return object : Sink {
            override fun write(pcm: ShortArray) {
                written(track.write(pcm, 0, pcm.size))
            }

            override fun close() {
                try {
                    track.stop()
                } finally {
                    track.release()
                }
            }
        }
    }

    /** The tune, one eighth note per call, at the tempo asked. */
    private fun chiptune(): (Double) -> ShortArray {
        var step = 0
        var lead = 0.0
        var low = 0.0
        return { bpm ->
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
            step = (step + 1) % melody.size
            pcm
        }
    }

    private fun freq(note: Int) = 440.0 * 2.0.pow((note - 69) / 12.0)
}
