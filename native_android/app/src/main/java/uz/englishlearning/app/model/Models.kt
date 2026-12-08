package uz.englishlearning.app.model

import org.json.JSONArray
import org.json.JSONObject

data class CefrLevel(
    val levelCode: String,
    val sortOrder: Int,
    val nameEn: String,
    val nameUz: String,
    val plannedUnits: Int,
    val plannedLessons: Int,
    val completedLessons: Int
)

data class UnitModel(
    val unitId: String,
    val levelCode: String,
    val unitNumber: Int,
    val titleEn: String,
    val titleUz: String,
    val grammarFocus: String,
    val plannedLessons: Int,
    val completedLessons: Int
)

data class LessonSummary(
    val lessonId: String,
    val levelCode: String,
    val unitId: String,
    val lessonNumber: Int,
    val titleEn: String,
    val titleUz: String,
    val topic: String,
    val durationMinutes: Int,
    val status: String,
    val exerciseScorePercent: Double,
    val currentStepIndex: Int
)

data class LessonDetail(
    val lessonId: String,
    val levelCode: String,
    val unitId: String,
    val lessonNumber: Int,
    val titleEn: String,
    val titleUz: String,
    val topic: String,
    val durationMinutes: Int,
    val communicationOutcome: String,
    val learningObjectives: JSONArray,
    val prerequisites: JSONArray,
    val dialogue: JSONObject,
    val listening: JSONObject,
    val speaking: JSONObject,
    val reading: JSONObject,
    val writing: JSONObject,
    val lessonSummary: JSONObject,
    val homework: JSONArray,
    val assessmentRule: JSONObject
) {
    fun dialogueAudioAsset(): String {
        val ref = dialogue.optJSONObject("audio_asset_ref")
            ?: listening.optJSONObject("audio_asset_ref")
        val file = ref?.optString("file").orEmpty()
        return if (file.isNotEmpty()) "audio/mp3/$levelCode/$file"
        else "audio/mp3/$levelCode/${lessonId}_dialogue.mp3"
    }

    fun readingAudioAsset(): String {
        val ref = reading.optJSONObject("audio_asset_ref")
        val file = ref?.optString("file").orEmpty()
        return if (file.isNotEmpty()) "audio/mp3/$levelCode/$file"
        else "audio/mp3/$levelCode/${lessonId}_reading.mp3"
    }
}

data class LessonProgress(
    val lessonId: String,
    val status: String = "not_started",
    val currentStepIndex: Int = 0,
    val completedSteps: List<Int> = emptyList(),
    val exerciseScorePercent: Double = 0.0,
    val speakingCompleted: Boolean = false,
    val writingCompleted: Boolean = false,
    val homeworkDone: List<Int> = emptyList(),
    val lastOpenedUtc: String? = null,
    val completedAtUtc: String? = null
) {
    val isMastered: Boolean
        get() = exerciseScorePercent >= 80.0 && speakingCompleted && writingCompleted
}

data class VocabularyItem(
    val vocabId: String,
    val lessonId: String,
    val levelCode: String,
    val en: String,
    val ipa: String,
    val pronunciationUz: String,
    val uz: String,
    val partOfSpeech: String,
    val topic: String,
    val exampleEn: String,
    val exampleUz: String,
    val collocations: String,
    val difficulty: Int,
    val srsStep: Int = 0,
    val masteryScore: Int = 0,
    val nextReviewUtc: String? = null,
    val lastReviewedUtc: String? = null
)

data class GrammarTopic(
    val grammarId: String,
    val lessonId: String,
    val levelCode: String,
    val pattern: String,
    val explanationUz: String,
    val forms: JSONObject,
    val examples: JSONArray,
    val commonMistakes: JSONArray,
    val practice: JSONArray
)

data class ExerciseItem(
    val exerciseId: String,
    val lessonId: String,
    val levelCode: String,
    val exerciseType: String,
    val sortOrder: Int,
    val payload: JSONObject
) {
    fun prompt(): String = when (exerciseType) {
        "multiple_choice" -> payload.optString("q")
        "fill_in_blank" -> payload.optString("sentence")
        "sentence_building" -> "So'zlardan to'g'ri gap tuzing:"
        "translation" -> {
            val dir = if (payload.optString("direction") == "uz-en")
                "Ingliz tiliga tarjima qiling:" else "O'zbek tiliga tarjima qiling:"
            "$dir\n${payload.optString("source")}"
        }
        else -> ""
    }

    fun options(): List<String> {
        val arr = payload.optJSONArray("options") ?: return emptyList()
        return List(arr.length()) { arr.optString(it) }
    }

    fun words(): List<String> {
        val arr = payload.optJSONArray("words") ?: return emptyList()
        return List(arr.length()) { arr.optString(it) }
    }

    fun correctIndex(): Int = payload.optInt("correct_index", 0)

    fun expectedAnswer(): String {
        if (exerciseType == "multiple_choice") {
            val opts = options()
            val idx = correctIndex()
            return if (idx in opts.indices) opts[idx] else ""
        }
        return payload.optString("answer")
    }

    fun explanationUz(): String = payload.optString("explanation_uz")
}

data class AiRoleplay(
    val roleplayId: String,
    val lessonId: String,
    val levelCode: String,
    val scenario: String,
    val aiRole: String,
    val learnerRole: String,
    val goal: String,
    val difficulty: String,
    val usefulExpressions: List<String>,
    val completionCriteria: List<String>
)

data class AiTutorTask(
    val lessonId: String,
    val levelCode: String,
    val targetGrammar: String,
    val targetVocabulary: List<String>,
    val conversationTask: String
)

data class AiChatMessage(
    val id: Long = 0,
    val lessonId: String? = null,
    val roleplayId: String? = null,
    val sender: String,
    val messageText: String,
    val feedbackUz: String? = null,
    val createdUtc: String = ""
)

data class AssessmentItem(
    val id: String,
    val type: String,
    val lessonId: String,
    val levelTag: String?,
    val prompt: String,
    val options: List<String>,
    val correctIndex: Int,
    val answer: String,
    val words: List<String>,
    val points: Int,
    val explanationUz: String
) {
    fun expectedAnswer(): String {
        if (type == "multiple_choice") {
            return if (correctIndex in options.indices) options[correctIndex] else ""
        }
        return answer
    }
}

data class AssessmentModel(
    val assessmentId: String,
    val levelCode: String?,
    val unitId: String?,
    val assessmentType: String,
    val titleUz: String,
    val durationMinutes: Int,
    val passPercent: Int?,
    val maxPoints: Int,
    val items: List<AssessmentItem>
)

data class AssessmentAttempt(
    val attemptId: Long,
    val assessmentId: String,
    val scorePoints: Int,
    val maxPoints: Int,
    val percent: Double,
    val passed: Boolean,
    val estimatedLevel: String?,
    val answersJson: String,
    val attemptedAtUtc: String
)

data class UserProfile(
    val firstName: String = "O'quvchi",
    val currentLevel: String = "A1",
    val dailyGoalMinutes: Int = 15,
    val streakDays: Int = 0,
    val totalXp: Int = 0,
    val themeMode: String = "system",
    val playbackSpeed: Double = 1.0,
    val unlockedLevels: List<String> = listOf("A1"),
    val lastLessonId: String? = null
)

data class DailyActivity(
    val activityDate: String,
    val minutesStudied: Int,
    val wordsLearned: Int,
    val lessonsCompleted: Int,
    val xpEarned: Int
)

data class DashboardSummary(
    val profile: UserProfile,
    val totalLessons: Int,
    val completedLessons: Int,
    val totalVocabulary: Int,
    val learnedWordsCount: Int,
    val dueReviewCount: Int,
    val todayMinutesStudied: Int,
    val todayWordsLearned: Int,
    val averageTestScore: Double,
    val lastLesson: LessonSummary?,
    val recommendedLesson: LessonSummary?,
    val recentActivity: List<DailyActivity>
)
