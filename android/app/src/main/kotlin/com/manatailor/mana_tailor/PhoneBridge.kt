package com.manatailor.mana_tailor

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Opens the dialler, WhatsApp and messages with everything filled in. */
class PhoneBridge(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "mana_tailor/phone")

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val number = call.argument<String>("number").orEmpty()
        val text = call.argument<String>("text").orEmpty()
        when (call.method) {
            "dial" -> result.success(open(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null))))
            "whatsApp" -> result.success(whatsApp(number, text))
            "whatsAppPicture" -> result.success(
                whatsAppPicture(number, text, File(call.argument<String>("path").orEmpty()))
            )
            "sms" -> result.success(
                open(
                    Intent(Intent.ACTION_SENDTO, Uri.fromParts("smsto", number, null))
                        .putExtra("sms_body", text)
                )
            )
            else -> result.notImplemented()
        }
    }

    /** The normal app first, then WhatsApp Business. Never a web browser. */
    private fun whatsApp(number: String, text: String): Boolean {
        val link = Uri.Builder().scheme("https").authority("wa.me").appendPath(number)
            .appendQueryParameter("text", text).build()
        return listOf("com.whatsapp", "com.whatsapp.w4b").any {
            open(Intent(Intent.ACTION_VIEW, link).setPackage(it))
        }
    }

    /**
     * The picture goes to the customer's own chat. WhatsApp's name for that chat
     * is not in its documents; a version that ignores it shows its list of
     * people instead.
     */
    private fun whatsAppPicture(number: String, text: String, file: File): Boolean {
        val uri = try {
            FileProvider.getUriForFile(activity, "${activity.packageName}.backup", file)
        } catch (_: IllegalArgumentException) {
            return false
        }
        return listOf("com.whatsapp", "com.whatsapp.w4b").any {
            val send = Intent(Intent.ACTION_SEND)
                .setType("image/png")
                .setPackage(it)
                .putExtra(Intent.EXTRA_STREAM, uri)
                .putExtra(Intent.EXTRA_TEXT, text)
                .putExtra("jid", "$number@s.whatsapp.net")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            send.clipData = ClipData.newRawUri(null, uri)
            open(send)
        }
    }

    private fun open(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
