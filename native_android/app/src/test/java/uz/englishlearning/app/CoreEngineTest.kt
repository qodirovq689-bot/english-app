package uz.englishlearning.app

import org.junit.Assert.*
import org.junit.Test
import uz.englishlearning.app.services.AiTutorEngine
import uz.englishlearning.app.services.SrsEngine
import uz.englishlearning.app.services.SrsRating

class CoreEngineTest {
    @Test
    fun srsEasyAdvancesStepAndMastery() {
        val now = 1_700_000_000_000L
        val res = SrsEngine.calculateNext(0, 20, SrsRating.EASY, now)
        assertEquals(1, res.nextStep)
        assertEquals(45, res.nextMasteryScore)
        assertEquals(86_400_000L, res.intervalMillis)
    }

    @Test
    fun srsForgotResetsStep() {
        val now = 1_700_000_000_000L
        val res = SrsEngine.calculateNext(4, 70, SrsRating.FORGOT, now)
        assertEquals(0, res.nextStep)
        assertEquals(50, res.nextMasteryScore)
        assertEquals(600_000L, res.intervalMillis)
    }

    @Test
    fun offlineTutorDetectsUzbekMistakes() {
        val reply1 = AiTutorEngine.buildOfflineReply("I fine today", "A1")
        assertFalse(reply1.usedOnlineModel)
        assertTrue(reply1.uzbekFeedback.contains("to be"))

        val reply2 = AiTutorEngine.buildOfflineReply("She work at school", "A1")
        assertTrue(reply2.uzbekFeedback.contains("-s/-es"))
    }
}
