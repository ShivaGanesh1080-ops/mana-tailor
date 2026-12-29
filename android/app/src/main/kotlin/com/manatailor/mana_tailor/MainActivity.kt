package com.manatailor.mana_tailor

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var voice: VoiceBridge? = null
    private var phone: PhoneBridge? = null
    private var reminder: ReminderBridge? = null
    private var files: FileBridge? = null
    private var recorder: RecorderBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        voice = VoiceBridge(this, messenger)
        phone = PhoneBridge(this, messenger)
        reminder = ReminderBridge(this, messenger)
        files = FileBridge(this, messenger)
        recorder = RecorderBridge(this, messenger)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent) // the reminder was tapped while the app was open
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (files?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        voice?.dispose()
        phone?.dispose()
        reminder?.dispose()
        files?.dispose()
        recorder?.dispose()
        voice = null
        phone = null
        reminder = null
        files = null
        recorder = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
