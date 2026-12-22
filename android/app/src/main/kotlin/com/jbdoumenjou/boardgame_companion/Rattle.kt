package com.jbdoumenjou.boardgame_companion

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin
import kotlin.random.Random

/**
 * Dice knocking against each other: two or three short clacks, made here.
 * A little higher or lower each time, so a shake does not sound like a
 * loop.
 */
class Rattle(private val random: Random = Random.Default) {
    private val rate = 22050
    private var track: AudioTrack? = null

    fun play() {
        val track = track ?: open().also { track = it }
        track.stop()
        track.reloadStaticData()
        track.playbackRate = (rate * (0.85 + random.nextDouble() * 0.3)).toInt()
        track.play()
    }

    fun release() {
        track?.release()
        track = null
    }

    private fun open(): AudioTrack {
        val pcm = clacks(rate, random)
        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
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
            .setBufferSizeInBytes(pcm.size * 2)
            .setTransferMode(AudioTrack.MODE_STATIC)
            .build()
        written(track.write(pcm, 0, pcm.size))
        return track
    }
}

/** Three clacks of dice in 90 ms: a knock of noise with a hard ring. */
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
