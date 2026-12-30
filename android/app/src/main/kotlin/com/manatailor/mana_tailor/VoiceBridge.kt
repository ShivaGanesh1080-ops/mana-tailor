package com.manatailor.mana_tailor

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Listening and speaking with Android's own SpeechRecognizer and
 * TextToSpeech. Every call from Dart is answered exactly once.
 * All methods run on the main thread, as both Android classes require.
 */
class VoiceBridge(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "mana_tailor/voice")
    private val main = Handler(Looper.getMainLooper())
    private val hush = Hush(activity, main)
    private var session: ListenSession? = null

    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean? = null
    private val waitingForTts = ArrayList<(Boolean) -> Unit>()
    private var speakResult: MethodChannel.Result? = null
    private var utterance = 0

    init {
        channel.setMethodCallHandler(this)
        startTts()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkListen" -> checkListen(call.argument<String>("locale")!!, result)
            "listen" -> listen(call, result)
            "stopListening" -> {
                session?.stop()
                result.success(null)
            }
            "cancelListening" -> {
                session?.finish(mapOf("error" to "cancelled"))
                result.success(null)
            }
            "checkSpeak" -> checkSpeak(call.argument<String>("locale")!!, result)
            "speak" -> speak(call, result)
            "stopSpeaking" -> {
                tts?.stop()
                finishSpeaking(false)
                result.success(null)
            }
            "openSpeechSettings" -> result.success(
                open(Intent("com.android.settings.TTS_SETTINGS")) ||
                    open(Intent(Settings.ACTION_SETTINGS))
            )
            "openMicSettings" -> result.success(
                open(Intent(Settings.ACTION_VOICE_INPUT_SETTINGS)) ||
                    open(Intent(Settings.ACTION_SETTINGS))
            )
            "openVoiceApp" -> {
                // Google's "Speech Recognition & Synthesis" does both jobs.
                val id = "com.google.android.tts"
                result.success(
                    open(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$id"))) ||
                        open(
                            Intent(
                                Intent.ACTION_VIEW,
                                Uri.parse("https://play.google.com/store/apps/details?id=$id")
                            )
                        )
                )
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        session?.finish(mapOf("error" to "cancelled"))
        finishSpeaking(false)
        tts?.shutdown()
        tts = null
        main.removeCallbacksAndMessages(null)
        hush.endNow()
    }

    private fun open(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    // ---------------------------------------------------------------- listen

    /** Is the language offered? "yes", "no" or "unknown" (try it and see). */
    private fun checkListen(locale: String, result: MethodChannel.Result) {
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.success("notInstalled")
            return
        }
        var answered = false
        fun answer(value: String) {
            main.post {
                if (!answered) {
                    answered = true
                    result.success(value)
                }
            }
        }
        // Some phones never answer this question at all.
        main.postDelayed({ answer("unknown") }, 3000)

        val language = locale.substringBefore('-')
        fun matches(tag: String) =
            Locale.forLanguageTag(tag.replace('_', '-')).language == language

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                val recognizer = SpeechRecognizer.createSpeechRecognizer(activity)
                recognizer.checkRecognitionSupport(
                    recognizeIntent(locale, emptyList()),
                    activity.mainExecutor,
                    object : RecognitionSupportCallback {
                        override fun onSupportResult(support: RecognitionSupport) {
                            val all = support.installedOnDeviceLanguages +
                                support.supportedOnDeviceLanguages +
                                support.pendingOnDeviceLanguages +
                                support.onlineLanguages
                            answer(
                                when {
                                    all.any(::matches) -> "yes"
                                    support.onlineLanguages.isNotEmpty() -> "no"
                                    // Only offline languages were listed;
                                    // the language may still work online.
                                    else -> "unknown"
                                }
                            )
                            recognizer.destroy()
                        }

                        override fun onError(error: Int) {
                            answer("unknown")
                            recognizer.destroy()
                        }
                    }
                )
            } catch (_: RuntimeException) {
                answer("unknown")
            }
            return
        }

        val details = RecognizerIntent.getVoiceDetailsIntent(activity)
        if (details == null) {
            answer("unknown")
            return
        }
        activity.sendOrderedBroadcast(
            details, null,
            object : BroadcastReceiver() {
                override fun onReceive(context: Context, intent: Intent) {
                    val languages = getResultExtras(true)
                        .getStringArrayList(RecognizerIntent.EXTRA_SUPPORTED_LANGUAGES)
                    answer(
                        when {
                            languages.isNullOrEmpty() -> "unknown"
                            languages.any(::matches) -> "yes"
                            else -> "no"
                        }
                    )
                }
            },
            main, Activity.RESULT_OK, null, null
        )
    }

    private fun recognizeIntent(locale: String, hints: List<String>, silence: Int = 1500) =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            // Longer where people stop to read a tape; recognisers may ignore these.
            putExtra(
                RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, silence
            )
            putExtra(
                RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS,
                silence
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && hints.isNotEmpty()) {
                putStringArrayListExtra(
                    RecognizerIntent.EXTRA_BIASING_STRINGS, ArrayList(hints)
                )
            }
        }

    private fun listen(call: MethodCall, result: MethodChannel.Result) {
        session?.finish(mapOf("error" to "cancelled"))
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.success(mapOf("error" to "notInstalled"))
            return
        }
        session = ListenSession(
            call.argument<Int>("id")!!,
            recognizeIntent(
                call.argument<String>("locale")!!,
                call.argument<List<String>>("hints") ?: emptyList(),
                call.argument<Int>("silence") ?: 1500
            ),
            result
        ).also { it.start() }
    }

    private inner class ListenSession(
        private val id: Int,
        private val intent: Intent,
        private var result: MethodChannel.Result?
    ) : RecognitionListener {
        private val recognizer = SpeechRecognizer.createSpeechRecognizer(activity)
        private var lastPartial = ""

        // A recogniser that never answers must not leave the screen waiting.
        private val giveUp = Runnable { finishWithText(emptyList()) }

        fun start() {
            recognizer.setRecognitionListener(this)
            main.postDelayed(giveUp, 45_000)
            hush.start()
            try {
                recognizer.startListening(intent)
            } catch (_: SecurityException) {
                finish(mapOf("error" to "permission"))
            }
        }

        fun stop() {
            recognizer.stopListening()
            main.removeCallbacks(giveUp)
            main.postDelayed(giveUp, 4_000)
        }

        fun finish(answer: Map<String, Any>) {
            val waiting = result ?: return
            result = null
            main.removeCallbacks(giveUp)
            if (session === this) session = null
            recognizer.destroy()
            hush.endSoon()
            waiting.success(answer)
        }

        private fun finishWithText(texts: List<String>) {
            // Some recognisers send an empty final result after good partials.
            val all = texts.filter { it.isNotBlank() }
                .ifEmpty { listOf(lastPartial).filter { it.isNotBlank() } }
            finish(if (all.isEmpty()) mapOf("error" to "nothingHeard") else mapOf("texts" to all))
        }

        private fun send(method: String, value: Any) {
            if (result != null) channel.invokeMethod(method, mapOf("id" to id, "value" to value))
        }

        override fun onReadyForSpeech(params: Bundle?) = send("ready", true)
        override fun onRmsChanged(rmsdB: Float) = send("level", rmsdB.toDouble())

        override fun onPartialResults(partial: Bundle?) {
            val text = partial?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull().orEmpty()
            if (text.isNotBlank()) {
                lastPartial = text
                send("partial", text)
            }
        }

        override fun onResults(results: Bundle?) = finishWithText(
            results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION).orEmpty()
        )

        override fun onError(error: Int) = finish(
            mapOf(
                "error" to when (error) {
                    SpeechRecognizer.ERROR_NETWORK,
                    SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "noInternet"
                    SpeechRecognizer.ERROR_NO_MATCH,
                    SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "nothingHeard"
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permission"
                    SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "busy"
                    12, 13 -> "languageMissing" // LANGUAGE_NOT_SUPPORTED / _UNAVAILABLE
                    else -> "failed"
                },
                "code" to error
            )
        )

        override fun onBeginningOfSpeech() {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }

    // ----------------------------------------------------------------- speak

    private fun startTts() {
        ttsReady = null
        tts = TextToSpeech(activity.applicationContext) { status ->
            main.post {
                ttsReady = status == TextToSpeech.SUCCESS
                tts?.setOnUtteranceProgressListener(progress)
                val waiting = ArrayList(waitingForTts)
                waitingForTts.clear()
                waiting.forEach { it(ttsReady == true) }
            }
        }
    }

    private fun whenTtsReady(action: (Boolean) -> Unit) {
        val ready = ttsReady
        if (ready != null) {
            action(ready)
            return
        }
        var done = false
        val once: (Boolean) -> Unit = {
            if (!done) {
                done = true
                action(it)
            }
        }
        waitingForTts.add(once)
        main.postDelayed({ once(false) }, 5000)
    }

    private fun checkSpeak(locale: String, result: MethodChannel.Result) {
        // Try again if there was no engine before; one may be installed now.
        if (ttsReady == false) {
            tts?.shutdown()
            startTts()
        }
        whenTtsReady { ready ->
            result.success(
                when {
                    !ready -> "notInstalled"
                    (tts?.isLanguageAvailable(Locale.forLanguageTag(locale))
                        ?: TextToSpeech.LANG_NOT_SUPPORTED) >= TextToSpeech.LANG_AVAILABLE -> "ready"
                    else -> "languageMissing"
                }
            )
        }
    }

    private fun speak(call: MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text")!!
        val locale = Locale.forLanguageTag(call.argument<String>("locale")!!)
        val rate = call.argument<Double>("rate")!!.toFloat()
        whenTtsReady { ready ->
            finishSpeaking(false)
            val engine = tts
            if (!ready || engine == null ||
                engine.setLanguage(locale) < TextToSpeech.LANG_AVAILABLE
            ) {
                result.success(false)
                return@whenTtsReady
            }
            engine.setSpeechRate(rate)
            speakResult = result
            val id = "u${++utterance}"
            // Not before the sound is on again after listening.
            main.postDelayed({
                if (speakResult === result &&
                    engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS
                ) {
                    finishSpeaking(false)
                }
            }, hush.remaining())
        }
    }

    private fun finishSpeaking(completed: Boolean) {
        val waiting = speakResult ?: return
        speakResult = null
        waiting.success(completed)
    }

    private val progress = object : UtteranceProgressListener() {
        private fun end(id: String?, completed: Boolean) {
            // Ignore the end of an utterance that was already replaced.
            main.post { if (id == "u$utterance") finishSpeaking(completed) }
        }

        override fun onStart(utteranceId: String?) {}
        override fun onDone(utteranceId: String?) = end(utteranceId, true)

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) = end(utteranceId, false)
        override fun onError(utteranceId: String?, errorCode: Int) = end(utteranceId, false)
        override fun onStop(utteranceId: String?, interrupted: Boolean) = end(utteranceId, false)
    }
}
