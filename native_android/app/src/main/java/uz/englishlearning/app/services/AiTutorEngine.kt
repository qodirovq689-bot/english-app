package uz.englishlearning.app.services

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import uz.englishlearning.app.model.AiRoleplay
import uz.englishlearning.app.model.AiTutorTask
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale

data class TutorReply(
    val englishReply: String,
    val uzbekFeedback: String,
    val usedOnlineModel: Boolean
)

class AiTutorEngine(private val context: Context) {
    private val prefs by lazy {
        context.getSharedPreferences("ai_tutor_secure_prefs", Context.MODE_PRIVATE)
    }

    fun saveApiConfig(apiKey: String, endpoint: String, model: String) {
        prefs.edit()
            .putString("api_key", apiKey.trim())
            .putString("endpoint", endpoint.trim().ifEmpty { "https://api.openai.com/v1/chat/completions" })
            .putString("model", model.trim().ifEmpty { "gpt-4o-mini" })
            .apply()
    }

    fun getApiKey(): String = prefs.getString("api_key", "").orEmpty()
    fun getEndpoint(): String = prefs.getString("endpoint", "https://api.openai.com/v1/chat/completions").orEmpty()
    fun getModel(): String = prefs.getString("model", "gpt-4o-mini").orEmpty()

    fun generateReply(
        userMessage: String,
        cefrLevel: String,
        roleplay: AiRoleplay? = null,
        task: AiTutorTask? = null
    ): TutorReply {
        val key = getApiKey()
        if (key.isNotEmpty()) {
            try {
                val online = callOnlineApi(userMessage, cefrLevel, roleplay, task, key, getEndpoint(), getModel())
                if (online != null) return online
            } catch (_: Exception) {
                // Offline fallback
            }
        }
        return buildOfflineReply(userMessage, cefrLevel, roleplay, task)
    }

    private fun callOnlineApi(
        userMessage: String,
        cefrLevel: String,
        roleplay: AiRoleplay?,
        task: AiTutorTask?,
        apiKey: String,
        endpoint: String,
        model: String
    ): TutorReply? {
        val sys = StringBuilder()
            .append("You are a patient English tutor for Uzbek learners at CEFR level $cefrLevel. ")
            .append("Reply briefly in English and return strict JSON: {\"english_reply\":\"...\",\"uzbek_feedback\":\"...\"}. ")
        if (roleplay != null) {
            sys.append("Roleplay: ${roleplay.scenario}. AI role: ${roleplay.aiRole}. Goal: ${roleplay.goal}. ")
        }
        if (task != null) {
            sys.append("Target grammar: ${task.targetGrammar}. ")
        }

        val conn = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 12000
            readTimeout = 15000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("Authorization", "Bearer $apiKey")
        }
        val body = JSONObject().apply {
            put("model", model)
            put("temperature", 0.6)
            put("messages", JSONArray().apply {
                put(JSONObject().put("role", "system").put("content", sys.toString()))
                put(JSONObject().put("role", "user").put("content", userMessage))
            })
        }
        OutputStreamWriter(conn.outputStream).use { it.write(body.toString()) }
        if (conn.responseCode !in 200..299) return null
        val respText = BufferedReader(InputStreamReader(conn.inputStream)).readText()
        val json = JSONObject(respText)
        val content = json.optJSONArray("choices")?.optJSONObject(0)
            ?.optJSONObject("message")?.optString("content").orEmpty().trim()
        if (content.isEmpty()) return null
        return try {
            val parsed = JSONObject(content)
            TutorReply(
                englishReply = parsed.optString("english_reply", content),
                uzbekFeedback = parsed.optString("uzbek_feedback", ""),
                usedOnlineModel = true
            )
        } catch (_: Exception) {
            TutorReply(content, "Onlayn AI ustoz javobi.", true)
        }
    }

    companion object {
        fun buildOfflineReply(
            userMessage: String,
            cefrLevel: String,
            roleplay: AiRoleplay? = null,
            task: AiTutorTask? = null
        ): TutorReply {
            val text = userMessage.trim()
            val lower = text.lowercase(Locale.US)
            val corrections = mutableListOf<String>()

            if (Regex("\\bi\\s+(fine|good|student|teacher|doctor)\\b").containsMatchIn(lower)) {
                corrections.add("\"to be\" fe'lini unutmang: masalan, \"I'm fine\" yoki \"I am a student\" deng.")
            }
            if (Regex("\\bi\\s+am\\s+agree\\b").containsMatchIn(lower)) {
                corrections.add("\"I am agree\" emas, \"I agree\" deyiladi.")
            }
            if (Regex("\\b(he|she|it)\\s+(go|like|work|have|do|live)\\b").containsMatchIn(lower)) {
                corrections.add("Present Simple da he/she/it bilan fe'lga -s/-es qo'shiladi (she works, he goes, she has).")
            }
            if (Regex("\\b(he|she|it)\\s+don'?t\\b").containsMatchIn(lower)) {
                corrections.add("He/she/it inkor shaklida \"don't\" emas, \"doesn't\" ishlatiladi.")
            }
            if (text.isNotEmpty() && text[0].isLowerCase() && text[0].isLetter()) {
                corrections.add("Gapni bosh harf bilan boshlang.")
            }

            val englishReply = when {
                roleplay != null -> {
                    val expr = roleplay.usefulExpressions.firstOrNull() ?: "Could you tell me more?"
                    if (lower.contains("bye") || lower.contains("thank")) {
                        "Great job in \"${roleplay.scenario}\"! Thank you and goodbye!"
                    } else {
                        "As ${roleplay.aiRole}, I understand you. Keep going toward your goal (${roleplay.goal}). Try using: \"$expr\"."
                    }
                }
                lower.contains("hello") || lower.contains("hi") || lower.contains("morning") ->
                    if (cefrLevel == "A1") "Hello! Nice to meet you. How are you today?"
                    else "Hello! Great to practice at $cefrLevel level. How is your day going?"
                lower.contains("how are you") ->
                    "I'm doing great, thank you! And how are you today?"
                lower.split(Regex("\\s+")).size < 3 ->
                    "Good start! Try writing a complete sentence (${task?.targetGrammar ?: "subject + verb"})."
                else -> {
                    val vocabHint = task?.targetVocabulary?.firstOrNull()
                        ?.let { " Next, try using the word \"$it\"." }.orEmpty()
                    "Nice sentence for $cefrLevel level!$vocabHint Tell me a little more!"
                }
            }

            val feedbackUz = if (corrections.isEmpty()) {
                "Oflayn AI ustoz ($cefrLevel): Jumingiz tushunarli! Yangi iboralarni qo'llashda davom eting."
            } else {
                "Tuzatishlar:\n• ${corrections.take(2).joinToString("\n• ")}"
            }

            return TutorReply(englishReply, feedbackUz, false)
        }
    }
}
