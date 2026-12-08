package uz.englishlearning.app.services

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

enum class SrsRating {
    EASY,   // Oson esladim
    HARD,   // Biroz qiynaldim
    FORGOT  // Eslay olmadim
}

data class SrsCalculationResult(
    val nextStep: Int,
    val nextMasteryScore: Int,
    val intervalMillis: Long,
    val nextReviewUtcIso: String
)

object SrsEngine {
    private val stepDays = intArrayOf(0, 1, 3, 7, 14, 30)

    fun calculateNext(
        currentStep: Int,
        currentMastery: Int,
        rating: SrsRating,
        nowMillis: Long = System.currentTimeMillis()
    ): SrsCalculationResult {
        val nextStep: Int
        val nextMastery: Int
        val intervalMs: Long

        when (rating) {
            SrsRating.EASY -> {
                nextStep = (currentStep + 1).coerceIn(1, stepDays.size - 1)
                nextMastery = (currentMastery + 25).coerceIn(0, 100)
                intervalMs = stepDays[nextStep] * 86_400_000L
            }
            SrsRating.HARD -> {
                nextStep = currentStep.coerceIn(1, stepDays.size - 1)
                nextMastery = (currentMastery + 10).coerceIn(0, 100)
                intervalMs = 86_400_000L
            }
            SrsRating.FORGOT -> {
                nextStep = 0
                nextMastery = (currentMastery - 20).coerceIn(0, 100)
                intervalMs = 10 * 60_000L
            }
        }

        val nextIso = toIsoUtc(nowMillis + intervalMs)
        return SrsCalculationResult(
            nextStep = nextStep,
            nextMasteryScore = nextMastery,
            intervalMillis = intervalMs,
            nextReviewUtcIso = nextIso
        )
    }

    fun formatIntervalUz(intervalMillis: Long): String {
        val days = intervalMillis / 86_400_000L
        if (days >= 1L) return "$days kundan keyin"
        val hours = intervalMillis / 3_600_000L
        if (hours >= 1L) return "$hours soatdan keyin"
        val mins = (intervalMillis / 60_000L).coerceAtLeast(1L)
        return "$mins daqiqadan keyin"
    }

    fun toIsoUtc(millis: Long): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        fmt.timeZone = TimeZone.getTimeZone("UTC")
        return fmt.format(Date(millis))
    }
}
