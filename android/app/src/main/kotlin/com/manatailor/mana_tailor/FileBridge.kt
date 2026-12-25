package com.manatailor.mana_tailor

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

/** Its own class, so it never clashes with a plugin's provider. */
class BackupFileProvider : FileProvider()

/** Shares a backup file and lets the person choose one to restore. */
class FileBridge(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "mana_tailor/files")
    private val main = Handler(Looper.getMainLooper())
    private var waiting: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "share" -> share(File(call.argument<String>("path").orEmpty()), result)
            "pick" -> pick(result)
            else -> result.notImplemented()
        }
    }

    private fun share(file: File, result: MethodChannel.Result) {
        try {
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.backup", file)
            val send = Intent(Intent.ACTION_SEND)
                .setType("application/zip")
                .putExtra(Intent.EXTRA_STREAM, uri)
                .putExtra(Intent.EXTRA_SUBJECT, file.name)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            // The chooser passes on the right to read only through the clip.
            send.clipData = android.content.ClipData.newRawUri(file.name, uri)
            activity.startActivity(Intent.createChooser(send, file.name))
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            result.success(false)
        } catch (e: IllegalArgumentException) {
            result.error("share", e.message, null)
        }
    }

    private fun pick(result: MethodChannel.Result) {
        waiting?.success(null)
        waiting = result
        val open = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            // Some apps lose the zip type; the contents are checked anyway.
            .setType("*/*")
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(open, REQUEST)
        } catch (e: ActivityNotFoundException) {
            waiting = null
            result.error("pick", e.message, null)
        }
    }

    /** True when the answer was for this bridge. */
    fun onActivityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != REQUEST) return false
        val result = waiting ?: return true
        waiting = null
        val uri = data?.data
        if (code != Activity.RESULT_OK || uri == null) {
            result.success(null)
        } else {
            copyIn(uri, result)
        }
        return true
    }

    /** Copies away from the screen's thread; the file may come from the cloud. */
    private fun copyIn(uri: Uri, result: MethodChannel.Result) {
        val target = File(activity.cacheDir, "chosen_backup.zip")
        thread {
            val problem = try {
                val input = activity.contentResolver.openInputStream(uri)
                    ?: throw IOException("no data")
                input.use { from -> target.outputStream().use { from.copyTo(it) } }
                null
            } catch (e: IOException) {
                e
            } catch (e: SecurityException) {
                e
            }
            main.post {
                if (problem == null) result.success(target.path)
                else result.error("pick", problem.message, null)
            }
        }
    }

    fun dispose() {
        waiting = null
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val REQUEST = 0x4D54 // "MT"
    }
}
