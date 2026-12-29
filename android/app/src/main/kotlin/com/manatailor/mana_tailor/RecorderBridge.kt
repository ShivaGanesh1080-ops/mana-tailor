package com.manatailor.mana_tailor

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/**
 * The microphone for the voice files inside the app: 16 kHz, one channel,
 * 16 bits, handed to Dart in pieces of a tenth of a second. Nothing is stored.
 */
class RecorderBridge(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "mana_tailor/recorder")
    private val main = Handler(Looper.getMainLooper())
    private var recording: Recording? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> result.success(start(call.argument<Int>("id")!!))
            "stop" -> {
                stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Null, or why it could not start. */
    private fun start(id: Int): String? {
        stop()
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) return "permission"
        val smallest = AudioRecord.getMinBufferSize(RATE, CHANNEL, FORMAT)
        if (smallest <= 0) return "failed"
        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE, CHANNEL, FORMAT,
                maxOf(smallest, RATE * 2) // a whole second, for slow phones
            )
        } catch (_: IllegalArgumentException) {
            return "failed"
        } catch (_: SecurityException) {
            return "permission"
        }
        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            return "busy"
        }
        try {
            record.startRecording()
        } catch (_: IllegalStateException) {
            record.release()
            return "busy"
        }
        recording = Recording(id, record).also { it.run() }
        return null
    }

    private fun stop() {
        recording?.on = false
        recording = null
    }

    fun dispose() {
        stop()
        channel.setMethodCallHandler(null)
    }

    private inner class Recording(private val id: Int, private val record: AudioRecord) {
        @Volatile
        var on = true

        fun run() {
            thread(name = "recorder") {
                val piece = ByteArray(RATE / 10 * 2)
                while (on) {
                    val size = record.read(piece, 0, piece.size)
                    if (size < 0) {
                        send("failed", size)
                        break
                    }
                    if (size > 0) send("sound", piece.copyOf(size))
                }
                try {
                    record.stop()
                } catch (_: IllegalStateException) {
                    // it had already stopped by itself
                }
                record.release()
            }
        }

        private fun send(method: String, value: Any) {
            main.post {
                if (on) channel.invokeMethod(method, mapOf("id" to id, "value" to value))
            }
        }
    }

    private companion object {
        const val RATE = 16000
        const val CHANNEL = AudioFormat.CHANNEL_IN_MONO
        const val FORMAT = AudioFormat.ENCODING_PCM_16BIT
    }
}
