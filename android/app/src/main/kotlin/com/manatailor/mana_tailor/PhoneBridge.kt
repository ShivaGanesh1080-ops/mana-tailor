package com.manatailor.mana_tailor

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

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
