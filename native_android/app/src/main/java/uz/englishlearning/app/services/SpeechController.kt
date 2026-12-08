package uz.englishlearning.app.services

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import java.util.Locale

class SpeechController(private val context: Context) {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsInitializing = false
    private var pendingText: String? = null
    private var pendingRate: Float = 0.9f
    private var recognizer: SpeechRecognizer? = null

    fun initTts(onReady: ((Boolean) -> Unit)? = null) {
        if (tts != null) {
            onReady?.invoke(ttsReady)
            return
        }
        ttsInitializing = true
        tts = TextToSpeech(context.applicationContext) { status ->
            ttsInitializing = false
            ttsReady = if (status == TextToSpeech.SUCCESS) {
                val res = tts?.setLanguage(Locale.US) ?: TextToSpeech.LANG_NOT_SUPPORTED
                res != TextToSpeech.LANG_MISSING_DATA && res != TextToSpeech.LANG_NOT_SUPPORTED
            } else {
                false
            }
            if (ttsReady && pendingText != null) {
                val txt = pendingText!!
                val r = pendingRate
                pendingText = null
                tts?.setSpeechRate(r)
                tts?.speak(txt, TextToSpeech.QUEUE_FLUSH, null, "utt_${System.currentTimeMillis()}")
            }
            onReady?.invoke(ttsReady)
        }
    }

    fun speakEnglish(text: String, rate: Float = 0.9f): Boolean {
        if (tts == null || ttsInitializing) {
            pendingText = text
            pendingRate = rate
            if (tts == null) initTts()
            return true
        }
        if (!ttsReady) return false
        tts?.setSpeechRate(rate)
        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "utt_${System.currentTimeMillis()}")
        return true
    }

    fun isSttAvailable(): Boolean = SpeechRecognizer.isRecognitionAvailable(context)

    fun startListening(
        onResult: (String) -> Unit,
        onError: (String) -> Unit
    ) {
        if (!isSttAvailable()) {
            onError("Qurilmada Speech-to-Text xizmati mavjud emas.")
            return
        }
        recognizer?.destroy()
        recognizer = SpeechRecognizer.createSpeechRecognizer(context).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onError(error: Int) {
                    onError("Nutqni tanishda xatolik (kod: $error).")
                }
                override fun onResults(results: Bundle?) {
                    val list = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    onResult(list?.firstOrNull().orEmpty())
                }
                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
        }
        recognizer?.startListening(intent)
    }

    fun compareTranscript(target: String, spoken: String): Int? {
        val tWords = target.lowercase(Locale.US)
            .replace(Regex("[^a-z0-9'\\s]"), "")
            .split(Regex("\\s+")).filter { it.isNotEmpty() }
        val sWords = spoken.lowercase(Locale.US)
            .replace(Regex("[^a-z0-9'\\s]"), "")
            .split(Regex("\\s+")).filter { it.isNotEmpty() }.toSet()
        if (tWords.isEmpty() || sWords.isEmpty()) return null
        val matched = tWords.count { it in sWords }
        return ((matched * 100.0) / tWords.size).toInt()
    }

    fun release() {
        try { tts?.stop(); tts?.shutdown() } catch (_: Exception) {}
        try { recognizer?.destroy() } catch (_: Exception) {}
        tts = null
        recognizer = null
    }
}
