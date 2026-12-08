package uz.englishlearning.app.data

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONArray
import org.json.JSONObject
import uz.englishlearning.app.model.*
import uz.englishlearning.app.services.BackupManager
import uz.englishlearning.app.services.SrsCalculationResult
import uz.englishlearning.app.services.SrsEngine
import uz.englishlearning.app.services.SrsRating
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class AppDatabase private constructor(private val context: Context) :
    SQLiteOpenHelper(context, DB_NAME, null, 2) {

    init {
        ensureDatabaseCopied()
    }

    private fun ensureDatabaseCopied() {
        val dbFile = context.getDatabasePath(DB_NAME)
        if (!dbFile.exists()) {
            dbFile.parentFile?.mkdirs()
            context.assets.open(DB_NAME).use { input ->
                FileOutputStream(dbFile).use { output ->
                    input.copyTo(output, bufferSize = 65536)
                }
            }
        }
    }

    override fun onConfigure(db: SQLiteDatabase) {
        super.onConfigure(db)
        db.setForeignKeyConstraintsEnabled(true)
    }

    override fun onCreate(db: SQLiteDatabase) {
        ensureRuntimeTables(db)
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        ensureRuntimeTables(db)
    }

    override fun onOpen(db: SQLiteDatabase) {
        super.onOpen(db)
        ensureRuntimeTables(db)
    }

    private fun ensureRuntimeTables(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS writing_submissions (
                lesson_id TEXT PRIMARY KEY REFERENCES lessons(lesson_id),
                draft_text TEXT NOT NULL DEFAULT '',
                submitted_utc TEXT
            );
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS daily_activity (
                activity_date TEXT PRIMARY KEY,
                minutes_studied INTEGER NOT NULL DEFAULT 0,
                words_learned INTEGER NOT NULL DEFAULT 0,
                lessons_completed INTEGER NOT NULL DEFAULT 0,
                xp_earned INTEGER NOT NULL DEFAULT 0
            );
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS ai_tutor_messages (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                lesson_id TEXT,
                roleplay_id TEXT,
                sender TEXT NOT NULL,
                message_text TEXT NOT NULL,
                correction_json TEXT,
                created_utc TEXT NOT NULL
            );
            """.trimIndent()
        )
        db.execSQL(
            """
            INSERT OR IGNORE INTO user_profile(id, first_name, current_level, daily_goal_minutes)
            VALUES (1, 'O''quvchi', 'A1', 15);
            """.trimIndent()
        )
    }

    private fun todayKey(): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        fmt.timeZone = TimeZone.getTimeZone("UTC")
        return fmt.format(Date())
    }

    private fun scalarInt(sql: String, args: Array<String>? = null): Int {
        readableDatabase.rawQuery(sql, args).use { c ->
            return if (c.moveToFirst()) c.getInt(0) else 0
        }
    }

    private fun scalarDouble(sql: String, args: Array<String>? = null): Double {
        readableDatabase.rawQuery(sql, args).use { c ->
            return if (c.moveToFirst()) c.getDouble(0) else 0.0
        }
    }

    fun getProfile(): UserProfile {
        readableDatabase.rawQuery("SELECT * FROM user_profile WHERE id = 1 LIMIT 1", null).use { c ->
            if (!c.moveToFirst()) return UserProfile()
            val unlocked = mutableListOf<String>()
            try {
                val arr = JSONArray(c.str("unlocked_levels_json", "[\"A1\"]"))
                for (i in 0 until arr.length()) unlocked.add(arr.optString(i))
            } catch (_: Exception) {
            }
            if (unlocked.isEmpty()) unlocked.add("A1")
            return UserProfile(
                firstName = c.str("first_name", "O'quvchi"),
                currentLevel = c.str("current_level", "A1"),
                dailyGoalMinutes = c.int("daily_goal_minutes", 15),
                streakDays = c.int("streak_days", 0),
                totalXp = c.int("total_xp", 0),
                themeMode = c.str("theme_mode", "system"),
                playbackSpeed = c.dbl("playback_speed", 1.0),
                unlockedLevels = unlocked,
                lastLessonId = c.strOrNull("last_lesson_id")
            )
        }
    }

    fun updateProfile(
        firstName: String? = null,
        currentLevel: String? = null,
        dailyGoalMinutes: Int? = null,
        themeMode: String? = null,
        playbackSpeed: Double? = null,
        unlockedLevels: List<String>? = null
    ) {
        val cv = ContentValues().apply {
            put("updated_utc", SrsEngine.toIsoUtc(System.currentTimeMillis()))
            if (firstName != null) put("first_name", firstName.trim())
            if (currentLevel != null) put("current_level", currentLevel)
            if (dailyGoalMinutes != null) put("daily_goal_minutes", dailyGoalMinutes)
            if (themeMode != null) put("theme_mode", themeMode)
            if (playbackSpeed != null) put("playback_speed", playbackSpeed)
            if (unlockedLevels != null) {
                put("unlocked_levels_json", JSONArray(unlockedLevels).toString())
            }
        }
        writableDatabase.update("user_profile", cv, "id = 1", null)
    }

    private fun recordDailyActivity(minutes: Int = 0, words: Int = 0, lessons: Int = 0, xp: Int = 0) {
        val db = writableDatabase
        val today = todayKey()
        db.execSQL(
            """
            INSERT INTO daily_activity(activity_date, minutes_studied, words_learned, lessons_completed, xp_earned)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(activity_date) DO UPDATE SET
                minutes_studied = minutes_studied + excluded.minutes_studied,
                words_learned = words_learned + excluded.words_learned,
                lessons_completed = lessons_completed + excluded.lessons_completed,
                xp_earned = xp_earned + excluded.xp_earned;
            """.trimIndent(),
            arrayOf(today, minutes, words, lessons, xp)
        )
        if (xp > 0) {
            db.execSQL("UPDATE user_profile SET total_xp = total_xp + ? WHERE id = 1", arrayOf(xp))
        }
        recalculateStreak(db)
    }

    private fun recalculateStreak(db: SQLiteDatabase) {
        val activeDates = mutableSetOf<String>()
        db.rawQuery("SELECT activity_date, minutes_studied, xp_earned FROM daily_activity ORDER BY activity_date DESC LIMIT 60", null).use { c ->
            while (c.moveToNext()) {
                if (c.getInt(1) > 0 || c.getInt(2) > 0) {
                    activeDates.add(c.getString(0))
                }
            }
        }
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        var streak = 0
        val now = System.currentTimeMillis()
        for (i in 0 until 60) {
            val key = fmt.format(Date(now - i * 86_400_000L))
            if (key in activeDates) streak++
            else if (i == 0) continue
            else break
        }
        db.execSQL("UPDATE user_profile SET streak_days = ? WHERE id = 1", arrayOf(streak))
    }

    fun getDashboardSummary(): DashboardSummary {
        val profile = getProfile()
        val totalLessons = scalarInt("SELECT COUNT(*) FROM lessons")
        val completedLessons = scalarInt("SELECT COUNT(*) FROM lesson_progress WHERE status = 'completed'")
        val totalVocab = scalarInt("SELECT COUNT(*) FROM vocabulary")
        val learnedWords = scalarInt("SELECT COUNT(*) FROM vocabulary_srs WHERE mastery_score >= 50")
        val nowIso = SrsEngine.toIsoUtc(System.currentTimeMillis())
        val dueReviews = scalarInt(
            "SELECT COUNT(*) FROM vocabulary_srs WHERE next_review_utc IS NOT NULL AND next_review_utc <= ?",
            arrayOf(nowIso)
        )

        var todayMin = 0
        var todayWords = 0
        readableDatabase.rawQuery(
            "SELECT minutes_studied, words_learned FROM daily_activity WHERE activity_date = ? LIMIT 1",
            arrayOf(todayKey())
        ).use { c ->
            if (c.moveToFirst()) {
                todayMin = c.getInt(0)
                todayWords = c.getInt(1)
            }
        }

        val avgTest = scalarDouble("SELECT AVG(percent) FROM assessment_attempts")

        val lastLesson = profile.lastLessonId?.let { lid ->
            queryLessonSummaries(
                """
                SELECT l.*, lp.status as progress_status, lp.exercise_score_percent, lp.current_step_index
                FROM lessons l LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
                WHERE l.lesson_id = ? LIMIT 1
                """.trimIndent(),
                arrayOf(lid)
            ).firstOrNull()
        }

        val recLesson = queryLessonSummaries(
            """
            SELECT l.*, lp.status as progress_status, lp.exercise_score_percent, lp.current_step_index
            FROM lessons l LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
            WHERE l.level_code = ? AND (lp.status IS NULL OR lp.status != 'completed')
            ORDER BY l.unit_id ASC, l.lesson_number ASC LIMIT 1
            """.trimIndent(),
            arrayOf(profile.currentLevel)
        ).firstOrNull()

        val recent = mutableListOf<DailyActivity>()
        readableDatabase.rawQuery(
            "SELECT * FROM daily_activity ORDER BY activity_date DESC LIMIT 7",
            null
        ).use { c ->
            while (c.moveToNext()) {
                recent.add(
                    DailyActivity(
                        activityDate = c.str("activity_date"),
                        minutesStudied = c.int("minutes_studied"),
                        wordsLearned = c.int("words_learned"),
                        lessonsCompleted = c.int("lessons_completed"),
                        xpEarned = c.int("xp_earned")
                    )
                )
            }
        }

        return DashboardSummary(
            profile = profile,
            totalLessons = totalLessons,
            completedLessons = completedLessons,
            totalVocabulary = totalVocab,
            learnedWordsCount = learnedWords,
            dueReviewCount = dueReviews,
            todayMinutesStudied = todayMin,
            todayWordsLearned = todayWords,
            averageTestScore = avgTest,
            lastLesson = lastLesson,
            recommendedLesson = recLesson,
            recentActivity = recent.reversed()
        )
    }

    fun getLevels(): List<CefrLevel> {
        val out = mutableListOf<CefrLevel>()
        readableDatabase.rawQuery(
            """
            SELECT lv.*,
              (SELECT COUNT(*) FROM lesson_progress lp
               JOIN lessons l ON l.lesson_id = lp.lesson_id
               WHERE l.level_code = lv.level_code AND lp.status = 'completed') as done_cnt
            FROM levels lv ORDER BY lv.sort_order ASC
            """.trimIndent(),
            null
        ).use { c ->
            while (c.moveToNext()) {
                out.add(
                    CefrLevel(
                        levelCode = c.str("level_code"),
                        sortOrder = c.int("sort_order"),
                        nameEn = c.str("name_en"),
                        nameUz = c.str("name_uz"),
                        plannedUnits = c.int("planned_units"),
                        plannedLessons = c.int("planned_lessons"),
                        completedLessons = c.int("done_cnt")
                    )
                )
            }
        }
        return out
    }

    fun getUnitsByLevel(levelCode: String): List<UnitModel> {
        val out = mutableListOf<UnitModel>()
        readableDatabase.rawQuery(
            """
            SELECT u.*,
              (SELECT COUNT(*) FROM lesson_progress lp
               JOIN lessons l ON l.lesson_id = lp.lesson_id
               WHERE l.unit_id = u.unit_id AND lp.status = 'completed') as done_cnt
            FROM units u WHERE u.level_code = ? ORDER BY u.unit_number ASC
            """.trimIndent(),
            arrayOf(levelCode)
        ).use { c ->
            while (c.moveToNext()) {
                out.add(
                    UnitModel(
                        unitId = c.str("unit_id"),
                        levelCode = c.str("level_code"),
                        unitNumber = c.int("unit_number"),
                        titleEn = c.str("title_en"),
                        titleUz = c.str("title_uz"),
                        grammarFocus = c.str("grammar_focus"),
                        plannedLessons = c.int("planned_lessons", 8),
                        completedLessons = c.int("done_cnt")
                    )
                )
            }
        }
        return out
    }

    fun getLessonsByUnit(unitId: String): List<LessonSummary> {
        return queryLessonSummaries(
            """
            SELECT l.*, lp.status as progress_status, lp.exercise_score_percent, lp.current_step_index
            FROM lessons l LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
            WHERE l.unit_id = ? ORDER BY l.lesson_number ASC
            """.trimIndent(),
            arrayOf(unitId)
        )
    }

    private fun queryLessonSummaries(sql: String, args: Array<String>?): List<LessonSummary> {
        val out = mutableListOf<LessonSummary>()
        readableDatabase.rawQuery(sql, args).use { c ->
            while (c.moveToNext()) {
                out.add(
                    LessonSummary(
                        lessonId = c.str("lesson_id"),
                        levelCode = c.str("level_code"),
                        unitId = c.str("unit_id"),
                        lessonNumber = c.int("lesson_number"),
                        titleEn = c.str("title_en"),
                        titleUz = c.str("title_uz"),
                        topic = c.str("topic"),
                        durationMinutes = c.int("duration_minutes", 12),
                        status = c.str("progress_status", "not_started"),
                        exerciseScorePercent = c.dbl("exercise_score_percent"),
                        currentStepIndex = c.int("current_step_index")
                    )
                )
            }
        }
        return out
    }

    fun getLessonDetail(lessonId: String): LessonDetail? {
        readableDatabase.rawQuery("SELECT * FROM lessons WHERE lesson_id = ? LIMIT 1", arrayOf(lessonId)).use { c ->
            if (!c.moveToFirst()) return null
            return LessonDetail(
                lessonId = c.str("lesson_id"),
                levelCode = c.str("level_code"),
                unitId = c.str("unit_id"),
                lessonNumber = c.int("lesson_number"),
                titleEn = c.str("title_en"),
                titleUz = c.str("title_uz"),
                topic = c.str("topic"),
                durationMinutes = c.int("duration_minutes", 12),
                communicationOutcome = c.str("communication_outcome"),
                learningObjectives = safeArr(c.str("learning_objectives_json", "[]")),
                prerequisites = safeArr(c.str("prerequisites_json", "[]")),
                dialogue = safeObj(c.str("dialogue_json", "{}")),
                listening = safeObj(c.str("listening_json", "{}")),
                speaking = safeObj(c.str("speaking_json", "{}")),
                reading = safeObj(c.str("reading_json", "{}")),
                writing = safeObj(c.str("writing_json", "{}")),
                lessonSummary = safeObj(c.str("lesson_summary_json", "{}")),
                homework = safeArr(c.str("homework_json", "[]")),
                assessmentRule = safeObj(c.str("assessment_rule_json", "{}"))
            )
        }
    }

    fun getLessonProgress(lessonId: String): LessonProgress {
        readableDatabase.rawQuery(
            "SELECT * FROM lesson_progress WHERE lesson_id = ? LIMIT 1",
            arrayOf(lessonId)
        ).use { c ->
            if (!c.moveToFirst()) return LessonProgress(lessonId = lessonId)
            val steps = safeIntList(c.str("completed_steps_json", "[]"))
            val hw = safeIntList(c.str("homework_done_json", "[]"))
            return LessonProgress(
                lessonId = lessonId,
                status = c.str("status", "not_started"),
                currentStepIndex = c.int("current_step_index"),
                completedSteps = steps,
                exerciseScorePercent = c.dbl("exercise_score_percent"),
                speakingCompleted = c.int("speaking_completed") == 1,
                writingCompleted = c.int("writing_completed") == 1,
                homeworkDone = hw,
                lastOpenedUtc = c.strOrNull("last_opened_utc"),
                completedAtUtc = c.strOrNull("completed_at_utc")
            )
        }
    }

    fun openLessonAndSaveStep(lessonId: String, stepIndex: Int) {
        val now = SrsEngine.toIsoUtc(System.currentTimeMillis())
        val existing = getLessonProgress(lessonId)
        val steps = (existing.completedSteps + stepIndex).distinct().sorted()
        val status = if (existing.status == "completed") "completed" else "in_progress"
        val cv = ContentValues().apply {
            put("lesson_id", lessonId)
            put("status", status)
            put("current_step_index", stepIndex)
            put("completed_steps_json", JSONArray(steps).toString())
            put("exercise_score_percent", existing.exerciseScorePercent)
            put("speaking_completed", if (existing.speakingCompleted) 1 else 0)
            put("writing_completed", if (existing.writingCompleted) 1 else 0)
            put("homework_done_json", JSONArray(existing.homeworkDone).toString())
            put("last_opened_utc", now)
            put("completed_at_utc", existing.completedAtUtc)
        }
        writableDatabase.insertWithOnConflict("lesson_progress", null, cv, SQLiteDatabase.CONFLICT_REPLACE)

        val pcv = ContentValues().apply {
            put("last_lesson_id", lessonId)
            put("updated_utc", now)
        }
        writableDatabase.update("user_profile", pcv, "id = 1", null)
    }

    fun updateLessonProgress(
        lessonId: String,
        exerciseScorePercent: Double? = null,
        speakingCompleted: Boolean? = null,
        writingCompleted: Boolean? = null,
        homeworkDone: List<Int>? = null,
        markCompletedIfReady: Boolean = false
    ): LessonProgress {
        val now = SrsEngine.toIsoUtc(System.currentTimeMillis())
        val prev = getLessonProgress(lessonId)
        val bestScore = if (exerciseScorePercent == null) prev.exerciseScorePercent
        else maxOf(exerciseScorePercent, prev.exerciseScorePercent)
        val speaking = speakingCompleted ?: prev.speakingCompleted
        val writing = writingCompleted ?: prev.writingCompleted
        val hw = homeworkDone ?: prev.homeworkDone
        val mastered = bestScore >= 80.0 && speaking && writing
        val isCompleted = prev.status == "completed" || (markCompletedIfReady && mastered)

        val cv = ContentValues().apply {
            put("lesson_id", lessonId)
            put("status", if (isCompleted) "completed" else "in_progress")
            put("current_step_index", prev.currentStepIndex)
            put("completed_steps_json", JSONArray(prev.completedSteps).toString())
            put("exercise_score_percent", bestScore)
            put("speaking_completed", if (speaking) 1 else 0)
            put("writing_completed", if (writing) 1 else 0)
            put("homework_done_json", JSONArray(hw).toString())
            put("last_opened_utc", now)
            put("completed_at_utc", if (isCompleted) (prev.completedAtUtc ?: now) else null)
        }
        writableDatabase.insertWithOnConflict("lesson_progress", null, cv, SQLiteDatabase.CONFLICT_REPLACE)

        if (prev.status != "completed" && isCompleted) {
            recordDailyActivity(minutes = 12, lessons = 1, xp = 50)
            val vocab = getLessonVocabulary(lessonId)
            var added = 0
            for (v in vocab) {
                val exists = scalarInt("SELECT COUNT(*) FROM vocabulary_srs WHERE vocab_id = ?", arrayOf(v.vocabId))
                if (exists == 0) {
                    val scv = ContentValues().apply {
                        put("vocab_id", v.vocabId)
                        put("step", 1)
                        put("mastery_score", 40)
                        put("next_review_utc", SrsEngine.toIsoUtc(System.currentTimeMillis() + 86_400_000L))
                        put("last_reviewed_utc", now)
                    }
                    writableDatabase.insert("vocabulary_srs", null, scv)
                    added++
                }
            }
            if (added > 0) recordDailyActivity(words = added)
        }
        return getLessonProgress(lessonId)
    }

    fun getWritingDraft(lessonId: String): String {
        readableDatabase.rawQuery(
            "SELECT draft_text FROM writing_submissions WHERE lesson_id = ? LIMIT 1",
            arrayOf(lessonId)
        ).use { c ->
            return if (c.moveToFirst()) c.getString(0) else ""
        }
    }

    fun saveWritingDraft(lessonId: String, text: String) {
        val cv = ContentValues().apply {
            put("lesson_id", lessonId)
            put("draft_text", text)
            put("submitted_utc", SrsEngine.toIsoUtc(System.currentTimeMillis()))
        }
        writableDatabase.insertWithOnConflict("writing_submissions", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun getLessonVocabulary(lessonId: String): List<VocabularyItem> =
        queryVocabulary(
            """
            SELECT v.*, vs.step as srs_step, vs.mastery_score, vs.next_review_utc, vs.last_reviewed_utc
            FROM vocabulary v LEFT JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
            WHERE v.lesson_id = ? ORDER BY v.vocab_id ASC
            """.trimIndent(),
            arrayOf(lessonId)
        )

    fun getVocabularyTopics(levelCode: String): List<String> {
        val out = mutableListOf<String>()
        val sql = if (levelCode == "ALL") "SELECT DISTINCT topic FROM vocabulary ORDER BY topic ASC"
        else "SELECT DISTINCT topic FROM vocabulary WHERE level_code = ? ORDER BY topic ASC"
        val args = if (levelCode == "ALL") null else arrayOf(levelCode)
        readableDatabase.rawQuery(sql, args).use { c ->
            while (c.moveToNext()) out.add(c.getString(0))
        }
        return out
    }

    fun searchVocabulary(
        levelCode: String = "ALL",
        topic: String = "ALL",
        statusFilter: String = "all",
        search: String = "",
        limit: Int = 100
    ): List<VocabularyItem> {
        val where = mutableListOf<String>()
        val args = mutableListOf<String>()
        if (levelCode != "ALL") {
            where.add("v.level_code = ?")
            args.add(levelCode)
        }
        if (topic != "ALL") {
            where.add("v.topic = ?")
            args.add(topic)
        }
        if (search.trim().isNotEmpty()) {
            where.add("(v.en LIKE ? OR v.uz LIKE ?)")
            val q = "%${search.trim()}%"
            args.add(q)
            args.add(q)
        }
        when (statusFilter) {
            "mastered" -> where.add("COALESCE(vs.mastery_score, 0) >= 80")
            "unlearned" -> where.add("vs.vocab_id IS NULL")
            "due" -> {
                where.add("vs.next_review_utc IS NOT NULL AND vs.next_review_utc <= ?")
                args.add(SrsEngine.toIsoUtc(System.currentTimeMillis()))
            }
        }
        val whereSql = if (where.isEmpty()) "" else "WHERE ${where.joinToString(" AND ")}"
        args.add(limit.toString())
        return queryVocabulary(
            """
            SELECT v.*, vs.step as srs_step, vs.mastery_score, vs.next_review_utc, vs.last_reviewed_utc
            FROM vocabulary v LEFT JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
            $whereSql ORDER BY v.level_code ASC, v.vocab_id ASC LIMIT ?
            """.trimIndent(),
            args.toTypedArray()
        )
    }

    fun getDueSrsVocabulary(limit: Int = 25): List<VocabularyItem> {
        val nowIso = SrsEngine.toIsoUtc(System.currentTimeMillis())
        val due = queryVocabulary(
            """
            SELECT v.*, vs.step as srs_step, vs.mastery_score, vs.next_review_utc, vs.last_reviewed_utc
            FROM vocabulary v JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
            WHERE vs.next_review_utc IS NULL OR vs.next_review_utc <= ?
            ORDER BY vs.next_review_utc ASC LIMIT ?
            """.trimIndent(),
            arrayOf(nowIso, limit.toString())
        )
        if (due.isNotEmpty()) return due
        val level = getProfile().currentLevel
        return queryVocabulary(
            """
            SELECT v.*, 0 as srs_step, 0 as mastery_score, NULL as next_review_utc, NULL as last_reviewed_utc
            FROM vocabulary v LEFT JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
            WHERE v.level_code = ? AND vs.vocab_id IS NULL
            ORDER BY v.vocab_id ASC LIMIT 10
            """.trimIndent(),
            arrayOf(level)
        )
    }

    fun recordSrsReview(item: VocabularyItem, rating: SrsRating): SrsCalculationResult {
        val nowMs = System.currentTimeMillis()
        val calc = SrsEngine.calculateNext(item.srsStep, item.masteryScore, rating, nowMs)
        val isNew = item.lastReviewedUtc == null
        val cv = ContentValues().apply {
            put("vocab_id", item.vocabId)
            put("step", calc.nextStep)
            put("mastery_score", calc.nextMasteryScore)
            put("next_review_utc", calc.nextReviewUtcIso)
            put("last_reviewed_utc", SrsEngine.toIsoUtc(nowMs))
        }
        writableDatabase.insertWithOnConflict("vocabulary_srs", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
        recordDailyActivity(minutes = 1, words = if (isNew) 1 else 0, xp = 5)
        return calc
    }

    private fun queryVocabulary(sql: String, args: Array<String>?): List<VocabularyItem> {
        val out = mutableListOf<VocabularyItem>()
        readableDatabase.rawQuery(sql, args).use { c ->
            while (c.moveToNext()) {
                out.add(
                    VocabularyItem(
                        vocabId = c.str("vocab_id"),
                        lessonId = c.str("lesson_id"),
                        levelCode = c.str("level_code"),
                        en = c.str("en"),
                        ipa = c.str("ipa"),
                        pronunciationUz = c.str("pronunciation_uz"),
                        uz = c.str("uz"),
                        partOfSpeech = c.str("part_of_speech"),
                        topic = c.str("topic"),
                        exampleEn = c.str("example_en"),
                        exampleUz = c.str("example_uz"),
                        collocations = c.str("collocations"),
                        difficulty = c.int("difficulty", 1),
                        srsStep = c.int("srs_step"),
                        masteryScore = c.int("mastery_score"),
                        nextReviewUtc = c.strOrNull("next_review_utc"),
                        lastReviewedUtc = c.strOrNull("last_reviewed_utc")
                    )
                )
            }
        }
        return out
    }

    fun getLessonGrammar(lessonId: String): List<GrammarTopic> =
        queryGrammar("SELECT * FROM grammar_topics WHERE lesson_id = ?", arrayOf(lessonId))

    fun getGrammarTopics(levelCode: String = "A1", search: String = "", limit: Int = 250): List<GrammarTopic> {
        val where = mutableListOf<String>()
        val args = mutableListOf<String>()
        if (levelCode != "ALL") {
            where.add("level_code = ?")
            args.add(levelCode)
        }
        if (search.trim().isNotEmpty()) {
            where.add("(pattern LIKE ? OR explanation_uz LIKE ?)")
            val q = "%${search.trim()}%"
            args.add(q)
            args.add(q)
        }
        val whereSql = if (where.isEmpty()) "" else "WHERE ${where.joinToString(" AND ")}"
        args.add(limit.toString())
        return queryGrammar("SELECT * FROM grammar_topics $whereSql ORDER BY grammar_id ASC LIMIT ?", args.toTypedArray())
    }

    private fun queryGrammar(sql: String, args: Array<String>?): List<GrammarTopic> {
        val out = mutableListOf<GrammarTopic>()
        readableDatabase.rawQuery(sql, args).use { c ->
            while (c.moveToNext()) {
                out.add(
                    GrammarTopic(
                        grammarId = c.str("grammar_id"),
                        lessonId = c.str("lesson_id"),
                        levelCode = c.str("level_code"),
                        pattern = c.str("pattern"),
                        explanationUz = c.str("explanation_uz"),
                        forms = safeObj(c.str("forms_json", "{}")),
                        examples = safeArr(c.str("examples_json", "[]")),
                        commonMistakes = safeArr(c.str("common_mistakes_json", "[]")),
                        practice = safeArr(c.str("practice_json", "[]"))
                    )
                )
            }
        }
        return out
    }

    fun getLessonExercises(lessonId: String): List<ExerciseItem> {
        val out = mutableListOf<ExerciseItem>()
        readableDatabase.rawQuery(
            "SELECT * FROM exercises WHERE lesson_id = ? ORDER BY sort_order ASC",
            arrayOf(lessonId)
        ).use { c ->
            while (c.moveToNext()) {
                out.add(
                    ExerciseItem(
                        exerciseId = c.str("exercise_id"),
                        lessonId = c.str("lesson_id"),
                        levelCode = c.str("level_code"),
                        exerciseType = c.str("exercise_type"),
                        sortOrder = c.int("sort_order"),
                        payload = safeObj(c.str("payload_json", "{}"))
                    )
                )
            }
        }
        return out
    }

    fun getLessonRoleplays(lessonId: String): List<AiRoleplay> {
        val out = mutableListOf<AiRoleplay>()
        readableDatabase.rawQuery(
            "SELECT * FROM ai_roleplays WHERE lesson_id = ?",
            arrayOf(lessonId)
        ).use { c ->
            while (c.moveToNext()) {
                val expr = safeStrList(c.str("useful_expressions_json", "[]"))
                val crit = safeStrList(c.str("completion_criteria_json", "[]"))
                out.add(
                    AiRoleplay(
                        roleplayId = c.str("roleplay_id"),
                        lessonId = c.str("lesson_id"),
                        levelCode = c.str("level_code"),
                        scenario = c.str("scenario"),
                        aiRole = c.str("ai_role"),
                        learnerRole = c.str("learner_role"),
                        goal = c.str("goal"),
                        difficulty = c.str("difficulty", "easy"),
                        usefulExpressions = expr,
                        completionCriteria = crit
                    )
                )
            }
        }
        return out
    }

    fun getLessonTutorTask(lessonId: String): AiTutorTask? {
        readableDatabase.rawQuery(
            "SELECT * FROM ai_tutor_tasks WHERE lesson_id = ? LIMIT 1",
            arrayOf(lessonId)
        ).use { c ->
            if (!c.moveToFirst()) return null
            return AiTutorTask(
                lessonId = c.str("lesson_id"),
                levelCode = c.str("level_code"),
                targetGrammar = c.str("target_grammar"),
                targetVocabulary = safeStrList(c.str("target_vocabulary_json", "[]")),
                conversationTask = c.str("conversation_task")
            )
        }
    }

    fun getAssessment(assessmentId: String): AssessmentModel? {
        readableDatabase.rawQuery(
            "SELECT * FROM assessments WHERE assessment_id = ? LIMIT 1",
            arrayOf(assessmentId)
        ).use { c ->
            if (!c.moveToFirst()) return null
            return parseAssessment(c)
        }
    }

    fun getAssessmentsByType(type: String): List<AssessmentModel> {
        val out = mutableListOf<AssessmentModel>()
        readableDatabase.rawQuery(
            "SELECT * FROM assessments WHERE assessment_type = ? ORDER BY assessment_id ASC",
            arrayOf(type)
        ).use { c ->
            while (c.moveToNext()) out.add(parseAssessment(c))
        }
        return out
    }

    private fun parseAssessment(c: Cursor): AssessmentModel {
        val id = c.str("assessment_id")
        val type = c.str("assessment_type")
        val lv = c.strOrNull("level_code")
        val unitId = c.strOrNull("unit_id")
        val title = when (type) {
            "placement_test" -> "Darajani aniqlash testi (Placement Test)"
            "level_final_test" -> "$lv daraja yakuniy testi"
            "unit_quiz" -> "${unitId ?: lv ?: ""} bo'lim testi"
            else -> id
        }
        val arr = safeArr(c.str("items_json", "[]"))
        val items = mutableListOf<AssessmentItem>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val optsArr = obj.optJSONArray("options")
            val opts = if (optsArr != null) List(optsArr.length()) { optsArr.optString(it) } else emptyList()
            val wordsArr = obj.optJSONArray("words")
            val words = if (wordsArr != null) List(wordsArr.length()) { wordsArr.optString(it) } else emptyList()
            items.add(
                AssessmentItem(
                    id = obj.optString("id"),
                    type = obj.optString("type", "multiple_choice"),
                    lessonId = obj.optString("lesson_id"),
                    levelTag = obj.optString("level_tag").ifEmpty { null },
                    prompt = obj.optString("q").ifEmpty { obj.optString("sentence") },
                    options = opts,
                    correctIndex = obj.optInt("correct_index", 0),
                    answer = obj.optString("answer"),
                    words = words,
                    points = obj.optInt("points", 1),
                    explanationUz = obj.optString("explanation_uz")
                )
            )
        }
        val maxPts = if (c.isNull(c.getColumnIndexOrThrow("max_points"))) {
            items.sumOf { it.points }
        } else c.int("max_points")

        val passPct = if (c.isNull(c.getColumnIndexOrThrow("pass_percent"))) null else c.int("pass_percent")
        return AssessmentModel(
            assessmentId = id,
            levelCode = lv,
            unitId = unitId,
            assessmentType = type,
            titleUz = title,
            durationMinutes = c.int("duration_minutes", 20),
            passPercent = passPct,
            maxPoints = maxPts,
            items = items
        )
    }

    fun buildFocusedAssessment(kind: String, levelCode: String): AssessmentModel {
        val items = mutableListOf<AssessmentItem>()
        when (kind) {
            "vocabulary" -> {
                val pool = queryVocabulary(
                    "SELECT *, 0 as srs_step, 0 as mastery_score, NULL as next_review_utc, NULL as last_reviewed_utc FROM vocabulary WHERE level_code = ? ORDER BY RANDOM() LIMIT 35",
                    arrayOf(levelCode)
                )
                for (i in 0 until minOf(10, pool.size)) {
                    val target = pool[i]
                    val dist = pool.filter { it.vocabId != target.vocabId }.take(3).map { it.uz }.toMutableList()
                    while (dist.size < 3) dist.add("boshqa variant")
                    val opts = (listOf(target.uz) + dist).shuffled()
                    items.add(
                        AssessmentItem(
                            id = "VOC_${target.vocabId}",
                            type = "multiple_choice",
                            lessonId = target.lessonId,
                            levelTag = levelCode,
                            prompt = "\"${target.en}\" (${target.ipa}) so'zining o'zbekcha ma'nosi nima?",
                            options = opts,
                            correctIndex = opts.indexOf(target.uz),
                            answer = "",
                            words = emptyList(),
                            points = 1,
                            explanationUz = "Misol: ${target.exampleEn} — ${target.exampleUz}"
                        )
                    )
                }
            }
            "grammar", "general" -> {
                readableDatabase.rawQuery(
                    "SELECT * FROM exercises WHERE level_code = ? AND exercise_type IN ('multiple_choice','fill_in_blank') ORDER BY RANDOM() LIMIT 15",
                    arrayOf(levelCode)
                ).use { c ->
                    while (c.moveToNext()) {
                        val payload = safeObj(c.str("payload_json", "{}"))
                        val ex = ExerciseItem(
                            c.str("exercise_id"),
                            c.str("lesson_id"),
                            c.str("level_code"),
                            c.str("exercise_type"),
                            c.int("sort_order"),
                            payload
                        )
                        items.add(
                            AssessmentItem(
                                id = ex.exerciseId,
                                type = ex.exerciseType,
                                lessonId = ex.lessonId,
                                levelTag = levelCode,
                                prompt = ex.prompt(),
                                options = ex.options(),
                                correctIndex = ex.correctIndex(),
                                answer = ex.expectedAnswer(),
                                words = emptyList(),
                                points = 1,
                                explanationUz = ex.explanationUz()
                            )
                        )
                    }
                }
            }
            else -> {
                readableDatabase.rawQuery(
                    "SELECT * FROM lessons WHERE level_code = ? ORDER BY RANDOM() LIMIT 4",
                    arrayOf(levelCode)
                ).use { c ->
                    while (c.moveToNext()) {
                        val lid = c.str("lesson_id")
                        val titleEn = c.str("title_en")
                        if (kind == "listening") {
                            val l = safeObj(c.str("listening_json", "{}"))
                            val script = l.optString("script")
                            val qs = l.optJSONArray("questions") ?: JSONArray()
                            for (i in 0 until qs.length()) {
                                val q = qs.optJSONObject(i) ?: continue
                                val optsArr = q.optJSONArray("options") ?: JSONArray()
                                val opts = List(optsArr.length()) { optsArr.optString(it) }
                                items.add(
                                    AssessmentItem(
                                        id = "${lid}_LQ$i",
                                        type = "multiple_choice",
                                        lessonId = lid,
                                        levelTag = levelCode,
                                        prompt = "[$titleEn]\nMatn: \"$script\"\n\nSavol: ${q.optString("q")}",
                                        options = opts,
                                        correctIndex = q.optInt("correct_index", 0),
                                        answer = "",
                                        words = emptyList(),
                                        points = 1,
                                        explanationUz = q.optString("explanation_uz")
                                    )
                                )
                            }
                        } else {
                            val r = safeObj(c.str("reading_json", "{}"))
                            val qs = r.optJSONArray("main_idea_questions") ?: r.optJSONArray("specific_information_questions") ?: JSONArray()
                            val q = qs.optJSONObject(0)
                            if (q != null) {
                                items.add(
                                    AssessmentItem(
                                        id = "${lid}_RQ0",
                                        type = "fill_in_blank",
                                        lessonId = lid,
                                        levelTag = levelCode,
                                        prompt = "[${r.optString("title", titleEn)}]\n${r.optString("text_en")}\n\nSavol: ${q.optString("q")}",
                                        options = emptyList(),
                                        correctIndex = 0,
                                        answer = q.optString("answer"),
                                        words = emptyList(),
                                        points = 1,
                                        explanationUz = "To'g'ri javob: ${q.optString("answer")}"
                                    )
                                )
                            }
                        }
                    }
                }
            }
        }
        val titleUz = when (kind) {
            "vocabulary" -> "$levelCode Lug'at testi"
            "grammar" -> "$levelCode Grammatika testi"
            "listening" -> "$levelCode Listening testi"
            "reading" -> "$levelCode Reading testi"
            else -> "$levelCode Umumiy bilim testi"
        }
        return AssessmentModel(
            assessmentId = "DYNAMIC_${kind.uppercase(Locale.US)}_$levelCode",
            levelCode = levelCode,
            unitId = null,
            assessmentType = "${kind}_test",
            titleUz = titleUz,
            durationMinutes = 15,
            passPercent = 75,
            maxPoints = items.size,
            items = items
        )
    }

    fun saveAssessmentAttempt(
        assessment: AssessmentModel,
        scorePoints: Int,
        maxPoints: Int,
        percent: Double,
        passed: Boolean,
        answersJson: String,
        estimatedLevel: String? = null
    ) {
        val db = writableDatabase
        val now = SrsEngine.toIsoUtc(System.currentTimeMillis())

        val acv = ContentValues().apply {
            put("assessment_id", assessment.assessmentId)
            put("level_code", assessment.levelCode)
            put("unit_id", assessment.unitId)
            put("assessment_type", assessment.assessmentType)
            put("duration_minutes", assessment.durationMinutes)
            put("pass_percent", assessment.passPercent)
            put("max_points", assessment.maxPoints)
            put("items_json", "[]")
        }
        db.insertWithOnConflict("assessments", null, acv, SQLiteDatabase.CONFLICT_IGNORE)

        val cv = ContentValues().apply {
            put("assessment_id", assessment.assessmentId)
            put("score_points", scorePoints)
            put("max_points", maxPoints)
            put("percent", percent)
            put("passed", if (passed) 1 else 0)
            put("estimated_level", estimatedLevel)
            put("answers_json", answersJson)
            put("attempted_at_utc", now)
        }
        db.insert("assessment_attempts", null, cv)

        recordDailyActivity(minutes = 5, xp = if (passed) 35 else 15)

        val order = listOf("A1", "A2", "B1", "B2", "C1")
        if (estimatedLevel != null) {
            val idx = order.indexOf(estimatedLevel)
            if (idx >= 0) {
                updateProfile(currentLevel = estimatedLevel, unlockedLevels = order.subList(0, idx + 1))
            }
        } else if (assessment.assessmentType == "level_final_test" && passed && assessment.levelCode != null) {
            val idx = order.indexOf(assessment.levelCode)
            if (idx >= 0 && idx + 1 < order.size) {
                val prof = getProfile()
                val nextLv = order[idx + 1]
                updateProfile(currentLevel = nextLv, unlockedLevels = (prof.unlockedLevels + nextLv).distinct())
            }
        }
    }

    fun getAssessmentAttempts(limit: Int = 20): List<AssessmentAttempt> {
        val out = mutableListOf<AssessmentAttempt>()
        readableDatabase.rawQuery(
            "SELECT * FROM assessment_attempts ORDER BY attempt_id DESC LIMIT ?",
            arrayOf(limit.toString())
        ).use { c ->
            while (c.moveToNext()) {
                out.add(
                    AssessmentAttempt(
                        attemptId = c.getLong(c.getColumnIndexOrThrow("attempt_id")),
                        assessmentId = c.str("assessment_id"),
                        scorePoints = c.int("score_points"),
                        maxPoints = c.int("max_points"),
                        percent = c.dbl("percent"),
                        passed = c.int("passed") == 1,
                        estimatedLevel = c.strOrNull("estimated_level"),
                        answersJson = c.str("answers_json", "[]"),
                        attemptedAtUtc = c.str("attempted_at_utc")
                    )
                )
            }
        }
        return out
    }

    fun getChatHistory(roleplayId: String? = null): List<AiChatMessage> {
        val out = mutableListOf<AiChatMessage>()
        val sql = if (roleplayId == null) {
            "SELECT * FROM ai_tutor_messages WHERE roleplay_id IS NULL ORDER BY id ASC LIMIT 100"
        } else {
            "SELECT * FROM ai_tutor_messages WHERE roleplay_id = ? ORDER BY id ASC LIMIT 100"
        }
        val args = if (roleplayId == null) null else arrayOf(roleplayId)
        readableDatabase.rawQuery(sql, args).use { c ->
            while (c.moveToNext()) {
                val corrRaw = c.strOrNull("correction_json")
                val fb = if (!corrRaw.isNullOrEmpty()) safeObj(corrRaw).optString("feedback_uz").ifEmpty { null } else null
                out.add(
                    AiChatMessage(
                        id = c.getLong(c.getColumnIndexOrThrow("id")),
                        lessonId = c.strOrNull("lesson_id"),
                        roleplayId = c.strOrNull("roleplay_id"),
                        sender = c.str("sender"),
                        messageText = c.str("message_text"),
                        feedbackUz = fb,
                        createdUtc = c.str("created_utc")
                    )
                )
            }
        }
        return out
    }

    fun saveChatMessage(lessonId: String?, roleplayId: String?, sender: String, text: String, feedbackUz: String? = null) {
        val cv = ContentValues().apply {
            put("lesson_id", lessonId)
            put("roleplay_id", roleplayId)
            put("sender", sender)
            put("message_text", text)
            put("correction_json", feedbackUz?.let { JSONObject().put("feedback_uz", it).toString() })
            put("created_utc", SrsEngine.toIsoUtc(System.currentTimeMillis()))
        }
        writableDatabase.insert("ai_tutor_messages", null, cv)
    }

    fun getWeakAreaRecommendations(): List<String> {
        val recs = mutableListOf<String>()
        readableDatabase.rawQuery(
            """
            SELECT l.lesson_id, l.title_uz, lp.exercise_score_percent
            FROM lesson_progress lp JOIN lessons l ON l.lesson_id = lp.lesson_id
            WHERE lp.exercise_score_percent > 0 AND lp.exercise_score_percent < 80
            ORDER BY lp.exercise_score_percent ASC LIMIT 3
            """.trimIndent(),
            null
        ).use { c ->
            while (c.moveToNext()) {
                recs.add("${c.getString(0)} (${c.getString(1)}): mashq ${c.getDouble(2).toInt()}% — qayta mashq tavsiya etiladi.")
            }
        }
        val weakWords = mutableListOf<String>()
        readableDatabase.rawQuery(
            """
            SELECT v.en, v.uz FROM vocabulary_srs vs JOIN vocabulary v ON v.vocab_id = vs.vocab_id
            WHERE vs.mastery_score < 50 ORDER BY vs.mastery_score ASC LIMIT 5
            """.trimIndent(),
            null
        ).use { c ->
            while (c.moveToNext()) weakWords.add("${c.getString(0)} (${c.getString(1)})")
        }
        if (weakWords.isNotEmpty()) {
            recs.add("Takrorlash kerak bo'lgan so'zlar: ${weakWords.joinToString(", ")}.")
        }
        if (recs.isEmpty()) {
            recs.add("Hozircha zaif nuqta aniqlanmadi. ${getProfile().currentLevel} darajasidagi keyingi darsni davom ettiring!")
        }
        return recs
    }

    fun exportBackup(): File = BackupManager.exportToJsonFile(context, readableDatabase)
    fun importBackup(json: String): Int = BackupManager.importFromJson(writableDatabase, json)

    private fun safeObj(raw: String): JSONObject = try { JSONObject(raw) } catch (_: Exception) { JSONObject() }
    private fun safeArr(raw: String): JSONArray = try { JSONArray(raw) } catch (_: Exception) { JSONArray() }
    private fun safeIntList(raw: String): List<Int> {
        val arr = safeArr(raw)
        return List(arr.length()) { arr.optInt(it) }
    }
    private fun safeStrList(raw: String): List<String> {
        val arr = safeArr(raw)
        return List(arr.length()) { arr.optString(it) }
    }

    private fun Cursor.str(col: String, fallback: String = ""): String {
        val idx = getColumnIndex(col)
        if (idx < 0 || isNull(idx)) return fallback
        return getString(idx) ?: fallback
    }

    private fun Cursor.strOrNull(col: String): String? {
        val idx = getColumnIndex(col)
        if (idx < 0 || isNull(idx)) return null
        return getString(idx)
    }

    private fun Cursor.int(col: String, fallback: Int = 0): Int {
        val idx = getColumnIndex(col)
        if (idx < 0 || isNull(idx)) return fallback
        return getInt(idx)
    }

    private fun Cursor.dbl(col: String, fallback: Double = 0.0): Double {
        val idx = getColumnIndex(col)
        if (idx < 0 || isNull(idx)) return fallback
        return getDouble(idx)
    }

    companion object {
        const val DB_NAME = "english_learning.db"
        @android.annotation.SuppressLint("StaticFieldLeak")
        @Volatile private var instance: AppDatabase? = null

        fun get(context: Context): AppDatabase {
            return instance ?: synchronized(this) {
                instance ?: AppDatabase(context.applicationContext).also { instance = it }
            }
        }
    }
}
