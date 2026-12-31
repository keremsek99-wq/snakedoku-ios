package com.keremsekerci.purl.ui

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sin

/** Synthesized stitch ticks, plucks and the tangle thud. No audio files, matching the iOS Sound class. */
object SoundPlayer {
    var enabled: Boolean = true
    private const val sampleRate = 44100

    fun stitch(progress: Double) {
        val midi = 84 + (progress.coerceIn(0.0, 1.0) * 12).toInt()
        play(midi, Voice.tick, 0.22f)
    }

    fun button(note: Int) = play(note, Voice.pluck, 0.55f)
    fun blocked() = play(52, Voice.tick, 0.3f)
    fun tangle() = play(40, Voice.thud, 0.7f)

    fun solvedTune(notes: IntArray) {
        notes.forEachIndexed { index, note ->
            val delay = (index * 180L)
            Thread {
                try {
                    Thread.sleep(delay)
                    button(note)
                } catch (_: InterruptedException) {
                }
            }.start()
        }
    }

    private enum class Voice { pluck, tick, thud }

    private fun play(midi: Int, voice: Voice, volume: Float) {
        if (!enabled) return
        Thread {
            try {
                val pcm = buffer(midi, voice)
                val track = AudioTrack.Builder()
                    .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                    .setAudioFormat(AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(sampleRate).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                    .setBufferSizeInBytes(pcm.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.setVolume(volume)
                track.write(pcm, 0, pcm.size)
                track.play()
                Thread.sleep((pcm.size * 1000L / sampleRate) + 30)
                track.release()
            } catch (_: Exception) {
            }
        }.start()
    }

    private fun buffer(midi: Int, voice: Voice): ShortArray {
        val frequency = 440.0 * 2.0.pow((midi - 69) / 12.0)
        val duration = when (voice) {
            Voice.pluck -> 0.45
            Voice.tick -> 0.06
            Voice.thud -> 0.35
        }
        val frames = (duration * sampleRate).toInt()
        val out = ShortArray(frames)
        for (i in 0 until frames) {
            val t = i.toDouble() / sampleRate
            val attack = minOf(1.0, t / 0.004)
            val sample = when (voice) {
                Voice.pluck -> {
                    val env = attack * exp(-t * 3.2)
                    (sin(2 * PI * frequency * t) + 0.45 * sin(4 * PI * frequency * t) * exp(-t * 4)) * env * 0.42
                }
                Voice.tick -> sin(2 * PI * frequency * t) * attack * exp(-t * 70) * 0.5
                Voice.thud -> {
                    val bend = frequency * (1 - 0.35 * minOf(1.0, t / duration))
                    (sin(2 * PI * bend * t) + 0.3 * sin(4 * PI * bend * t)) * attack * exp(-t * 9) * 0.6
                }
            }
            val tail = minOf(1.0, (duration - t) / 0.01)
            out[i] = (sample * tail * 32767).toInt().coerceIn(-32767, 32767).toShort()
        }
        return out
    }
}

object HapticPlayer {
    var enabled: Boolean = true
    fun pulse(context: android.content.Context, ms: Long) {
        if (!enabled) return
        val vibrator = if (android.os.Build.VERSION.SDK_INT >= 31) {
            val manager = context.getSystemService(android.os.VibratorManager::class.java)
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(android.content.Context.VIBRATOR_SERVICE) as? android.os.Vibrator
        } ?: return
        if (android.os.Build.VERSION.SDK_INT >= 26) {
            vibrator.vibrate(android.os.VibrationEffect.createOneShot(ms, android.os.VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(ms)
        }
    }
}
