package com.djdev.spinplayer

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class VoiceControl(private val activity: Activity, messenger: BinaryMessenger) {
    private val handler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "com.djdev.spinplayer/voice_control")
    private val audioManager = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val speechAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private var resumed = false
    private var disposed = false
    private var listenResult: MethodChannel.Result? = null
    private var speakResult: MethodChannel.Result? = null
    private var recognizer: SpeechRecognizer? = null
    private var listenTimeout: Runnable? = null
    private var speakTimeout: Runnable? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsGeneration = 0L
    private var utteranceId: String? = null
    private var nextSession = 0L
    private var focusRequest: AudioFocusRequest? = null
    private var focusListener: AudioManager.OnAudioFocusChangeListener? = null
    private var focusGeneration = 0L

    init {
        channel.setMethodCallHandler(::onMethodCall)
    }

    fun onResume() {
        if (!disposed) resumed = true
    }

    fun onPause() {
        resumed = false
        cancelAll("La Activity ha pasado a segundo plano.")
        shutdownTts()
    }

    fun dispose() {
        if (disposed) return
        disposed = true
        resumed = false
        channel.setMethodCallHandler(null)
        cancelAll("El controlador de voz se ha cerrado.")
        shutdownTts()
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.error("cancelled", "El controlador de voz se ha cerrado.", null)
            return
        }
        when (call.method) {
            "availability" -> {
                try {
                    result.success(SpeechRecognizer.isRecognitionAvailable(activity))
                } catch (error: Exception) {
                    result.error("unavailable", error.message, null)
                }
            }
            "listen" -> listen(result)
            "cancel" -> {
                finishListen("cancelled", "Escucha cancelada.")
                result.success(null)
            }
            "speak" -> {
                val text = (call.arguments as? Map<*, *>)?.get("text") as? String
                if (text.isNullOrBlank() || text.length > MAX_TEXT_LENGTH) {
                    result.error("invalid_arguments", "text debe contener entre 1 y $MAX_TEXT_LENGTH caracteres.", null)
                } else {
                    speak(text, result)
                }
            }
            "stopSpeaking" -> {
                finishSpeak("cancelled", "Locucion cancelada.")
                result.success(null)
            }
            "adjustVolume" -> {
                val direction = (call.arguments as? Map<*, *>)?.get("direction")
                val adjustment = when (direction) {
                    "up" -> AudioManager.ADJUST_RAISE
                    "down" -> AudioManager.ADJUST_LOWER
                    else -> null
                }
                if (adjustment == null) {
                    result.error("invalid_arguments", "direction debe ser up o down.", null)
                } else if (requireForeground(result)) {
                    try {
                        audioManager.adjustStreamVolume(AudioManager.STREAM_MUSIC, adjustment, 0)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("volume_error", error.message, null)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun requireForeground(result: MethodChannel.Result): Boolean {
        if (!resumed) {
            result.error("not_resumed", "La Activity debe estar RESUMED.", null)
            return false
        }
        return true
    }

    private fun requireIdle(result: MethodChannel.Result): Boolean {
        if (listenResult != null || speakResult != null) {
            result.error("busy", "Ya hay una operacion de voz pendiente.", null)
            return false
        }
        return true
    }

    private fun listen(result: MethodChannel.Result) {
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("microphone_permission", "Falta el permiso RECORD_AUDIO.", null)
            return
        }
        if (!requireForeground(result) || !requireIdle(result)) return
        try {
            if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
                result.error("unavailable", "No hay servicio de reconocimiento de voz.", null)
                return
            }
        } catch (error: Exception) {
            result.error("unavailable", error.message, null)
            return
        }
        listenResult = result
        // The recognition service owns its recording focus; requesting another
        // focus here can cancel recognition when that service takes the focus.
        try {
            val sessionRecognizer = SpeechRecognizer.createSpeechRecognizer(activity)
            recognizer = sessionRecognizer
            sessionRecognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = Unit
                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() = Unit
                override fun onPartialResults(partialResults: Bundle?) = Unit
                override fun onEvent(eventType: Int, params: Bundle?) = Unit

                override fun onResults(results: Bundle?) {
                    if (recognizer !== sessionRecognizer || listenResult !== result) return
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.take(3).orEmpty()
                    if (matches.isEmpty()) {
                        finishListen("no_match", "No se ha reconocido ninguna frase.")
                    } else {
                        finishListen(matches = matches)
                    }
                }

                override fun onError(error: Int) {
                    if (recognizer !== sessionRecognizer || listenResult !== result) return
                    val code = when (error) {
                        SpeechRecognizer.ERROR_NO_MATCH -> "no_match"
                        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "speech_timeout"
                        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "busy"
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "microphone_permission"
                        SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
                        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "unavailable"
                        else -> "recognition_error"
                    }
                    finishListen(code, "Error de reconocimiento de Android: $error.", error)
                }
            })
            listenTimeout = Runnable {
                if (listenResult === result) finishListen("timeout", "La escucha ha superado los 15 segundos.")
            }.also { handler.postDelayed(it, LISTEN_TIMEOUT_MS) }
            sessionRecognizer.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-ES")
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            })
        } catch (error: SecurityException) {
            finishListen("microphone_permission", error.message)
        } catch (error: Exception) {
            finishListen("unavailable", error.message)
        }
    }

    private fun finishListen(
        code: String? = null,
        message: String? = null,
        androidError: Int? = null,
        matches: List<String> = emptyList()
    ) {
        val result = listenResult ?: return
        // Invalidate the session before cancel/destroy, which can trigger late callbacks.
        listenResult = null
        listenTimeout?.let { handler.removeCallbacks(it) }
        listenTimeout = null
        val previous = recognizer
        recognizer = null
        if (previous != null) {
            cleanup("cancel recognition") { previous.cancel() }
            cleanup("destroy recognition") { previous.destroy() }
        }
        abandonFocus()
        if (code == null) result.success(matches)
        else result.error(code, message, androidError?.let { mapOf("androidError" to it) })
    }

    private fun speak(text: String, result: MethodChannel.Result) {
        if (!requireForeground(result) || !requireIdle(result)) return
        speakResult = result
        val id = "spin-voice-${++nextSession}"
        utteranceId = id
        if (!requestFocus()) {
            finishSpeak("audio_focus_denied", "Android ha denegado el audio focus.")
            return
        }
        // Covers initialization as well as engines that never emit a terminal callback.
        speakTimeout = Runnable {
            if (speakResult === result) {
                finishSpeak("timeout", "La locucion ha superado los 60 segundos.")
                shutdownTts()
            }
        }.also { handler.postDelayed(it, SPEAK_TIMEOUT_MS) }
        if (ttsReady) {
            startSpeaking(text, id)
            return
        }
        val generation = ++ttsGeneration
        try {
            tts = TextToSpeech(activity.applicationContext) { status ->
                handler.post {
                    if (generation != ttsGeneration || speakResult !== result || disposed) return@post
                    val engine = tts
                    if (status != TextToSpeech.SUCCESS || engine == null) {
                        finishSpeak("tts_unavailable", "No se pudo inicializar TTS.")
                        shutdownTts()
                        return@post
                    }
                    try {
                        val language = engine.setLanguage(Locale.forLanguageTag("es-ES"))
                        if (language < TextToSpeech.LANG_AVAILABLE) {
                            finishSpeak("tts_language_unavailable", "El motor TTS no tiene espanol disponible.")
                            shutdownTts()
                            return@post
                        }
                        if (engine.setAudioAttributes(speechAttributes) != TextToSpeech.SUCCESS) {
                            finishSpeak("tts_error", "El motor TTS ha rechazado los atributos de audio.")
                            shutdownTts()
                            return@post
                        }
                        val listenerStatus = engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                            override fun onStart(utteranceId: String?) = Unit

                            override fun onDone(utteranceId: String?) {
                                completeUtterance(generation, utteranceId)
                            }

                            @Deprecated("Required by UtteranceProgressListener")
                            override fun onError(utteranceId: String?) {
                                completeUtterance(generation, utteranceId, "tts_error")
                            }

                            override fun onError(utteranceId: String?, errorCode: Int) {
                                completeUtterance(generation, utteranceId, "tts_error", errorCode)
                            }

                            override fun onStop(utteranceId: String?, interrupted: Boolean) {
                                completeUtterance(generation, utteranceId, "cancelled")
                            }
                        })
                        if (listenerStatus != TextToSpeech.SUCCESS) {
                            finishSpeak("tts_error", "El motor TTS ha rechazado el listener de progreso.")
                            shutdownTts()
                            return@post
                        }
                        ttsReady = true
                        startSpeaking(text, id)
                    } catch (error: Exception) {
                        finishSpeak("tts_error", error.message)
                        shutdownTts()
                    }
                }
            }
        } catch (error: Exception) {
            finishSpeak("tts_unavailable", error.message)
            shutdownTts()
        }
    }

    private fun startSpeaking(text: String, id: String) {
        try {
            if (tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) {
                finishSpeak("tts_error", "El motor TTS ha rechazado la locucion.")
            }
        } catch (error: Exception) {
            finishSpeak("tts_error", error.message)
        }
    }

    private fun completeUtterance(generation: Long, id: String?, code: String? = null, error: Int? = null) {
        handler.post {
            if (generation == ttsGeneration && id != null && id == utteranceId) {
                finishSpeak(code, code?.let { "TTS: $it." }, error)
            }
        }
    }

    private fun finishSpeak(code: String? = null, message: String? = null, androidError: Int? = null) {
        val result = speakResult ?: return
        speakResult = null
        utteranceId = null
        speakTimeout?.let { handler.removeCallbacks(it) }
        speakTimeout = null
        if (code != null) {
            tts?.let { engine -> cleanup("stop TTS") { engine.stop() } }
        }
        // Cancellation during initialization must not leave an engine waiting on a stale result.
        if (!ttsReady) shutdownTts()
        abandonFocus()
        if (code == null) result.success(null)
        else result.error(code, message, androidError?.let { mapOf("androidError" to it) })
    }

    private fun shutdownTts() {
        ++ttsGeneration
        val previous = tts
        tts = null
        ttsReady = false
        if (previous != null) {
            cleanup("stop TTS") { previous.stop() }
            cleanup("shutdown TTS") { previous.shutdown() }
        }
    }

    @Suppress("DEPRECATION")
    private fun requestFocus(): Boolean {
        val generation = ++focusGeneration
        val listener = AudioManager.OnAudioFocusChangeListener { change ->
            handler.post {
                if (generation != focusGeneration || focusListener == null) return@post
                if (change == AudioManager.AUDIOFOCUS_LOSS ||
                    change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT ||
                    change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK
                ) {
                    handleFocusLoss()
                }
            }
        }
        focusListener = listener
        return try {
            val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(speechAttributes)
                    .setOnAudioFocusChangeListener(listener, handler)
                    .setAcceptsDelayedFocusGain(false)
                    .build()
                focusRequest = request
                audioManager.requestAudioFocus(request)
            } else {
                audioManager.requestAudioFocus(listener, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            }
            granted == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } catch (error: Exception) {
            Log.w(TAG, "Audio focus request failed", error)
            false
        }
    }

    private fun handleFocusLoss() {
        finishListen("audio_focus_lost", "Se ha perdido el audio focus.")
        finishSpeak("audio_focus_lost", "Se ha perdido el audio focus.")
    }

    @Suppress("DEPRECATION")
    private fun abandonFocus() {
        ++focusGeneration
        val request = focusRequest
        val listener = focusListener
        focusRequest = null
        focusListener = null
        cleanup("abandon audio focus") {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && request != null) {
                audioManager.abandonAudioFocusRequest(request)
            } else if (listener != null) {
                audioManager.abandonAudioFocus(listener)
            }
        }
    }

    private fun cancelAll(message: String) {
        finishListen("cancelled", message)
        finishSpeak("cancelled", message)
    }

    private fun cleanup(operation: String, action: () -> Unit) {
        try {
            action()
        } catch (error: Exception) {
            Log.w(TAG, "Failed to $operation", error)
        }
    }

    companion object {
        private const val TAG = "SpinVoiceControl"
        private const val MAX_TEXT_LENGTH = 500
        private const val LISTEN_TIMEOUT_MS = 15_000L
        private const val SPEAK_TIMEOUT_MS = 60_000L
    }
}
