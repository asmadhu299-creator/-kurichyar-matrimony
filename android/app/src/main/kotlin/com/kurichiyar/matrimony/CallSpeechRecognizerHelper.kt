package com.kurichiyar.matrimony

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel

/** Safe, main-thread guarded wrapper around Android SpeechRecognizer for call privacy checks. */
class CallSpeechRecognizerHelper(
    private val activity: Activity,
    private val channel: MethodChannel,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var isListening = false
    private var isDestroyed = false
    private var useMalayalamNext = false
    private var restartRunnable: Runnable? = null

    fun isAvailable(): Boolean = try {
        !isDestroyed &&
            SpeechRecognizer.isRecognitionAvailable(activity) &&
            ContextCompat.checkSelfPermission(activity, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
    } catch (_: Throwable) {
        false
    }

    fun start(): Boolean {
        if (isDestroyed || !isAvailable()) {
            emitStatus("unavailable")
            return false
        }
        isListening = true
        mainHandler.post { startSessionLocked() }
        return true
    }

    fun stop() {
        isListening = false
        restartRunnable?.let { mainHandler.removeCallbacks(it) }
        restartRunnable = null
        mainHandler.post { destroyRecognizer() }
    }

    fun destroy() {
        isDestroyed = true
        stop()
    }

    private fun startSessionLocked() {
        if (!isListening || isDestroyed || activity.isFinishing || activity.isDestroyed) return
        try {
            destroyRecognizer()
            val instance = SpeechRecognizer.createSpeechRecognizer(activity)
            recognizer = instance
            val locale = if (useMalayalamNext) "ml-IN" else "en-IN"
            useMalayalamNext = !useMalayalamNext
            instance.setRecognitionListener(createListener(locale))

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, locale)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            }
            instance.startListening(intent)
            emitStatus("listening:$locale")
        } catch (_: Throwable) {
            isListening = false
            emitStatus("fallback")
        }
    }

    private fun scheduleRestart(delayMs: Long) {
        if (!isListening || isDestroyed) return
        restartRunnable?.let { mainHandler.removeCallbacks(it) }
        val task = Runnable { startSessionLocked() }
        restartRunnable = task
        mainHandler.postDelayed(task, delayMs)
    }

    private fun destroyRecognizer() {
        try {
            recognizer?.cancel()
            recognizer?.destroy()
        } catch (_: Throwable) {
        } finally {
            recognizer = null
        }
    }

    private fun emitTranscript(bundle: Bundle?, locale: String, isFinal: Boolean) {
        val matches = bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION) ?: return
        val combined = matches.joinToString(" ").trim()
        if (combined.isEmpty()) return
        try {
            channel.invokeMethod("onTranscript", mapOf("text" to combined, "locale" to locale, "isFinal" to isFinal))
        } catch (_: Throwable) {}
    }

    private fun emitStatus(status: String) {
        mainHandler.post {
            try {
                channel.invokeMethod("onStatus", mapOf("status" to status))
            } catch (_: Throwable) {}
        }
    }

    private fun createListener(locale: String) = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}

        override fun onPartialResults(partialResults: Bundle?) {
            emitTranscript(partialResults, locale, isFinal = false)
        }

        override fun onResults(results: Bundle?) {
            emitTranscript(results, locale, isFinal = true)
            scheduleRestart(350L)
        }

        override fun onError(error: Int) {
            val recoverable = error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT
            if (recoverable && isListening && !isDestroyed) {
                scheduleRestart(600L)
            } else {
                isListening = false
                emitStatus("standby:$error")
            }
        }
    }
}
