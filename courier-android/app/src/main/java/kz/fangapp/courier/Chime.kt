package kz.fangapp.courier

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.sin

/**
 * The new-offer alert: the same soft two-tone chime as the iOS apps (~3.6 s, gentle attack and fade),
 * synthesized in code so no audio file is needed. Volume is the courier's choice: off / quiet / medium / loud.
 */
class Chime(context: Context) {
    enum class Level(val title: String, val gain: Float) {
        OFF("Выкл", 0f), QUIET("Тихо", 0.15f), MEDIUM("Средне", 0.3f), LOUD("Громко", 0.5f)
    }

    private val prefs = context.getSharedPreferences("courier_settings", Context.MODE_PRIVATE)
    private val pcm: ShortArray = synthesize()
    private var track: AudioTrack? = null

    var level: Level
        get() = runCatching { Level.valueOf(prefs.getString("alertLevel", Level.MEDIUM.name)!!) }.getOrDefault(Level.MEDIUM)
        set(value) = prefs.edit().putString("alertLevel", value.name).apply()

    fun play() {
        val gain = level.gain
        if (gain <= 0f) return
        track?.release()
        val t = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(pcm.size * 2)
            .build()
        t.write(pcm, 0, pcm.size)
        t.setVolume(gain)
        t.play()
        track = t
    }

    private fun synthesize(): ShortArray {
        // (frequency Hz, start s, length s)
        val notes = listOf(
            Triple(659.25, 0.00, 1.60), Triple(880.0, 0.35, 1.80),
            Triple(659.25, 1.40, 1.60), Triple(880.0, 1.75, 1.85),
        )
        val total = (RATE * LENGTH).toInt()
        val mix = DoubleArray(total)
        for ((freq, start, length) in notes) {
            val from = (start * RATE).toInt()
            val count = min((length * RATE).toInt(), total - from)
            for (i in 0 until count) {
                val t = i.toDouble() / RATE
                val attack = min(1.0, t / 0.02)
                val release = min(1.0, (length - t) / 0.2).coerceAtLeast(0.0)
                val env = attack * exp(-2.2 * t) * release
                // A touch of the octave makes it a bell rather than a beep.
                val s = sin(2 * PI * freq * t) + 0.25 * sin(4 * PI * freq * t)
                mix[from + i] += s * env * 0.45
            }
        }
        return ShortArray(total) { (mix[it].coerceIn(-1.0, 1.0) * Short.MAX_VALUE).toInt().toShort() }
    }

    private companion object {
        const val RATE = 22050
        const val LENGTH = 3.6
    }
}
