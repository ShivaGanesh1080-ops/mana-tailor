package com.manatailor.mana_tailor

import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.SystemClock

/**
 * Keeps the phone's sound off while it listens. Google's recogniser plays a
 * tone whenever it starts and stops, and offers no way to turn that off.
 *
 * Only the media sound is touched: turning off the ring or notification sound
 * could change the phone's ringing. What was already silent is left alone.
 */
class Hush(context: Context, private val main: Handler) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val notes = context.getSharedPreferences("hush", Context.MODE_PRIVATE)
    private var on = false
    private var endsAt = 0L
    private val end = Runnable { endNow() }

    init {
        // The app was killed while listening: the sound must not stay off.
        if (notes.getBoolean(KEY, false)) {
            on = true
            endNow()
        }
    }

    fun start() {
        main.removeCallbacks(end)
        endsAt = 0
        if (on || audio.isStreamMute(STREAM)) return
        on = true
        notes.edit().putBoolean(KEY, true).commit()
        set(AudioManager.ADJUST_MUTE)
    }

    /** The closing tone may come a moment after the answer. */
    fun endSoon() {
        if (!on) return
        endsAt = SystemClock.uptimeMillis() + TAIL_MS
        main.removeCallbacks(end)
        main.postAtTime(end, endsAt)
    }

    /** How long until something can be heard again. */
    fun remaining(): Long =
        if (on) maxOf(0, endsAt - SystemClock.uptimeMillis()) + 30 else 0

    fun endNow() {
        main.removeCallbacks(end)
        if (!on) return
        on = false
        set(AudioManager.ADJUST_UNMUTE)
        notes.edit().putBoolean(KEY, false).apply()
    }

    private fun set(change: Int) = try {
        audio.adjustStreamVolume(STREAM, change, 0)
    } catch (_: SecurityException) {
        // Some phones forbid it at times; then the tone is heard.
    }

    private companion object {
        const val STREAM = AudioManager.STREAM_MUSIC
        const val KEY = "muted"
        const val TAIL_MS = 400L
    }
}
