package com.jbdoumenjou.boardgame_companion

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin
import kotlin.random.Random

/** A short sound loaded once, played again and again at any [rate]. */
interface Clip {
    fun play(rate: Int)

    fun release()
}

/**
 * Dice knocking against each other: two or three short clacks, made here.
 * A little higher or lower each time, so a shake does not sound like a
 * loop. A clip that fails to [open] is tried again at the next jolt.
 */
class Rattle(
    private val open: () -> Clip = { speakerClip(clacks(RATE, Random.Default)) },
    private val random: Random = Random.Default,
) {
    private var clip: Clip? = null

    fun play() {
        val clip = clip ?: open().also { clip = it }
        clip.play((RATE * (0.85 + random.nextDouble() * 0.3)).toInt())
    }

    fun release() {
        clip?.release()
        clip = null
    }
}

const val RATE = 22050

/** [pcm] on the phone's speaker, at the game volume. */
fun speakerClip(pcm: ShortArray): Clip {
    val track = AudioTrack.Builder()
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .setAudioFormat(
            AudioFormat.Builder()
                .setSampleRate(RATE)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build(),
        )
        .setBufferSizeInBytes(pcm.size * 2)
        .setTransferMode(AudioTrack.MODE_STATIC)
        .build()
    try {
        written(track.write(pcm, 0, pcm.size))
    } catch (e: RuntimeException) {
        track.release()
        throw e
    }
    return object : Clip {
        override fun play(rate: Int) {
            track.stop()
            track.reloadStaticData()
            track.playbackRate = rate
            track.play()
        }

        override fun release() = track.release()
    }
}

/**
 * A rattle at a jolt: the [tick] first, so that the shaking hand feels it
 * even when the [sound] is off or fails.
 */
fun rattleAndTick(sound: Boolean, rattle: () -> Unit, tick: () -> Unit) {
    tick()
    if (sound) rattle()
}

/**
 * Three clacks of dice in 90 ms: a knock of noise with a hard ring. The web
 * makes the same in Dart (lib/features/dice/clacks.dart): keep them in step.
 */
fun clacks(rate: Int, random: Random): ShortArray {
    val pcm = DoubleArray(rate * 90 / 1000)
    for ((start, pitch, loud) in listOf(Triple(0.0, 2400.0, 1.0), Triple(0.028, 3100.0, 0.7), Triple(0.061, 2700.0, 0.5))) {
        val from = (start * rate).toInt()
        for (i in from until pcm.size) {
            val t = (i - from).toDouble() / rate
            val knock = (random.nextDouble() * 2 - 1) * exp(-t * 600)
            val ring = sin(2 * PI * pitch * t) * exp(-t * 250)
            pcm[i] += loud * (0.45 * knock + 0.35 * ring)
        }
    }
    return ShortArray(pcm.size) { (pcm[it].coerceIn(-1.0, 1.0) * 26000).toInt().toShort() }
}
