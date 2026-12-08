import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/assessment_model.dart';
import '../models/exercise_model.dart';
import '../models/grammar_model.dart';
import '../models/lesson_model.dart';
import '../models/level_model.dart';
import '../models/roleplay_model.dart';
import '../models/user_profile_model.dart';
import '../models/vocabulary_model.dart';
import '../services/backup_service.dart';
import '../services/srs_service.dart';
import 'database_helper.dart';

class DashboardSummary {
  final UserProfile profile;
  final int totalLessons;
  final int completedLessons;
  final int totalVocabulary;
  final int learnedWordsCount;
  final int dueReviewCount;
  final int todayMinutesStudied;
  final int todayWordsLearned;
  final double averageTestScore;
  final LessonSummaryInfo? lastLesson;
  final LessonSummaryInfo? recommendedLesson;
  final List<DailyActivity> recentActivity;

  const DashboardSummary({
    required this.profile,
    required this.totalLessons,
    required this.completedLessons,
    required this.totalVocabulary,
    required this.learnedWordsCount,
    required this.dueReviewCount,
    required this.todayMinutesStudied,
    required this.todayWordsLearned,
    required this.averageTestScore,
    this.lastLesson,
    this.recommendedLesson,
    this.recentActivity = const [],
  });
}

class LearningRepository {
  final DatabaseHelper dbHelper;

  LearningRepository(this.dbHelper);

  Future<Database> get _db => dbHelper.database;

  String _todayKey() {
    final now = DateTime.now().toUtc();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<UserProfile> getProfile() async {
    final db = await _db;
    final rows = await db.query('user_profile', where: 'id = 1', limit: 1);
    if (rows.isEmpty) return const UserProfile();
    return UserProfile.fromMap(rows.first);
  }

  Future<void> updateProfile({
    String? firstName,
    String? currentLevel,
    int? dailyGoalMinutes,
    String? themeMode,
    double? playbackSpeed,
    List<String>? unlockedLevels,
  }) async {
    final db = await _db;
    final updates = <String, Object?>{
      'updated_utc': DateTime.now().toUtc().toIso8601String(),
    };
    if (firstName != null) updates['first_name'] = firstName.trim();
    if (currentLevel != null) updates['current_level'] = currentLevel;
    if (dailyGoalMinutes != null) updates['daily_goal_minutes'] = dailyGoalMinutes;
    if (themeMode != null) updates['theme_mode'] = themeMode;
    if (playbackSpeed != null) updates['playback_speed'] = playbackSpeed;
    if (unlockedLevels != null) {
      updates['unlocked_levels_json'] = jsonEncode(unlockedLevels);
    }
    await db.update('user_profile', updates, where: 'id = 1');
  }

  Future<void> _recordDailyActivity({
    int minutes = 0,
    int words = 0,
    int lessons = 0,
    int xp = 0,
  }) async {
    final db = await _db;
    final today = _todayKey();
    await db.execute('''
      INSERT INTO daily_activity(activity_date, minutes_studied, words_learned, lessons_completed, xp_earned)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(activity_date) DO UPDATE SET
        minutes_studied = minutes_studied + excluded.minutes_studied,
        words_learned = words_learned + excluded.words_learned,
        lessons_completed = lessons_completed + excluded.lessons_completed,
        xp_earned = xp_earned + excluded.xp_earned;
    ''', [today, minutes, words, lessons, xp]);

    if (xp > 0) {
      await db.execute(
        'UPDATE user_profile SET total_xp = total_xp + ? WHERE id = 1',
        [xp],
      );
    }
    await _recalculateStreak(db);
  }

  Future<void> _recalculateStreak(Database db) async {
    final rows = await db.query(
      'daily_activity',
      orderBy: 'activity_date DESC',
      limit: 60,
    );
    if (rows.isEmpty) return;

    int streak = 0;
    DateTime cursor = DateTime.now().toUtc();
    final activeDates = rows
        .where((r) =>
            ((r['minutes_studied'] as num?)?.toInt() ?? 0) > 0 ||
            ((r['xp_earned'] as num?)?.toInt() ?? 0) > 0)
        .map((r) => r['activity_date'] as String)
        .toSet();

    for (int i = 0; i < 60; i++) {
      final d = cursor.subtract(Duration(days: i));
      final key = '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
      if (activeDates.contains(key)) {
        streak++;
      } else if (i == 0) {
        // Streak still valid if studied yesterday
        continue;
      } else {
        break;
      }
    }
    await db.update('user_profile', {'streak_days': streak}, where: 'id = 1');
  }

  Future<DashboardSummary> getDashboardSummary() async {
    final db = await _db;
    final profile = await getProfile();

    final totalLessons = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM lessons'),
        ) ??
        864;
    final completedLessons = Sqflite.firstIntValue(
          await db.rawQuery(
              "SELECT COUNT(*) FROM lesson_progress WHERE status = 'completed'"),
        ) ??
        0;
    final totalVocab = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM vocabulary'),
        ) ??
        10560;
    final learnedWords = Sqflite.firstIntValue(
          await db.rawQuery(
              'SELECT COUNT(*) FROM vocabulary_srs WHERE mastery_score >= 50'),
        ) ??
        0;

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final dueReviewCount = Sqflite.firstIntValue(
          await db.rawQuery(
              'SELECT COUNT(*) FROM vocabulary_srs WHERE next_review_utc IS NOT NULL AND next_review_utc <= ?',
              [nowIso]),
        ) ??
        0;

    final todayRow = await db.query(
      'daily_activity',
      where: 'activity_date = ?',
      whereArgs: [_todayKey()],
      limit: 1,
    );
    final todayMinutes = todayRow.isEmpty
        ? 0
        : (todayRow.first['minutes_studied'] as num?)?.toInt() ?? 0;
    final todayWords = todayRow.isEmpty
        ? 0
        : (todayRow.first['words_learned'] as num?)?.toInt() ?? 0;

    final avgRes = await db
        .rawQuery('SELECT AVG(percent) as avg_pct FROM assessment_attempts');
    final avgScore = avgRes.isEmpty
        ? 0.0
        : ((avgRes.first['avg_pct'] as num?)?.toDouble() ?? 0.0);

    LessonSummaryInfo? lastLesson;
    if (profile.lastLessonId != null) {
      final lastRows = await db.rawQuery('''
        SELECT l.*, lp.status as progress_status, lp.exercise_score_percent, lp.current_step_index
        FROM lessons l
        LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
        WHERE l.lesson_id = ?
      ''', [profile.lastLessonId]);
      if (lastRows.isNotEmpty) {
        lastLesson = LessonSummaryInfo.fromMap(lastRows.first);
      }
    }

    final recRows = await db.rawQuery('''
      SELECT l.*, lp.status as progress_status, lp.exercise_score_percent, lp.current_step_index
      FROM lessons l
      LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
      WHERE l.level_code = ? AND (lp.status IS NULL OR lp.status != 'completed')
      ORDER BY l.unit_id ASC, l.lesson_number ASC
      LIMIT 1
    ''', [profile.currentLevel]);
    LessonSummaryInfo? recLesson;
    if (recRows.isNotEmpty) {
      recLesson = LessonSummaryInfo.fromMap(recRows.first);
    }

    final activityRows = await db.query(
      'daily_activity',
      orderBy: 'activity_date DESC',
      limit: 7,
    );

    return DashboardSummary(
      profile: profile,
      totalLessons: totalLessons,
      completedLessons: completedLessons,
      totalVocabulary: totalVocab,
      learnedWordsCount: learnedWords,
      dueReviewCount: dueReviewCount,
      todayMinutesStudied: todayMinutes,
      todayWordsLearned: todayWords,
      averageTestScore: avgScore,
      lastLesson: lastLesson,
      recommendedLesson: recLesson,
      recentActivity:
          activityRows.map(DailyActivity.fromMap).toList().reversed.toList(),
    );
  }

  Future<List<CefrLevel>> getLevels() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT lv.*,
        (SELECT COUNT(*) FROM lesson_progress lp
         JOIN lessons l ON l.lesson_id = lp.lesson_id
         WHERE l.level_code = lv.level_code AND lp.status = 'completed') as done_cnt
      FROM levels lv
      ORDER BY lv.sort_order ASC
    ''');
    return rows
        .map((r) => CefrLevel.fromMap(r,
            completed: (r['done_cnt'] as num?)?.toInt() ?? 0))
        .toList();
  }

  Future<List<UnitModel>> getUnitsByLevel(String levelCode) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT u.*,
        (SELECT COUNT(*) FROM lesson_progress lp
         JOIN lessons l ON l.lesson_id = lp.lesson_id
         WHERE l.unit_id = u.unit_id AND lp.status = 'completed') as done_cnt
      FROM units u
      WHERE u.level_code = ?
      ORDER BY u.unit_number ASC
    ''', [levelCode]);
    return rows
        .map((r) => UnitModel.fromMap(r,
            completed: (r['done_cnt'] as num?)?.toInt() ?? 0))
        .toList();
  }

  Future<List<LessonSummaryInfo>> getLessonsByUnit(String unitId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT l.*, lp.status as progress_status, lp.exercise_score_percent, lp.current_step_index
      FROM lessons l
      LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
      WHERE l.unit_id = ?
      ORDER BY l.lesson_number ASC
    ''', [unitId]);
    return rows.map(LessonSummaryInfo.fromMap).toList();
  }

  Future<LessonDetail?> getLessonDetail(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'lessons',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LessonDetail.fromMap(rows.first);
  }

  Future<LessonProgress> getLessonProgress(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'lesson_progress',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return LessonProgress(lessonId: lessonId);
    return LessonProgress.fromMap(rows.first);
  }

  Future<List<VocabularyItem>> getLessonVocabulary(String lessonId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT v.*, vs.step as srs_step, vs.mastery_score, vs.next_review_utc, vs.last_reviewed_utc
      FROM vocabulary v
      LEFT JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
      WHERE v.lesson_id = ?
      ORDER BY v.vocab_id ASC
    ''', [lessonId]);
    return rows.map(VocabularyItem.fromMap).toList();
  }

  Future<List<GrammarTopic>> getLessonGrammar(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'grammar_topics',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
    );
    return rows.map(GrammarTopic.fromMap).toList();
  }

  Future<List<ExerciseItem>> getLessonExercises(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'exercises',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      orderBy: 'sort_order ASC',
    );
    return rows.map(ExerciseItem.fromMap).toList();
  }

  Future<List<AiRoleplay>> getLessonRoleplays(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'ai_roleplays',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
    );
    return rows.map(AiRoleplay.fromMap).toList();
  }

  Future<AiTutorTask?> getLessonTutorTask(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'ai_tutor_tasks',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AiTutorTask.fromMap(rows.first);
  }

  Future<String> getWritingDraft(String lessonId) async {
    final db = await _db;
    final rows = await db.query(
      'writing_submissions',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return '';
    return rows.first['draft_text'] as String? ?? '';
  }

  Future<void> saveWritingDraft(String lessonId, String draftText) async {
    final db = await _db;
    await db.insert(
      'writing_submissions',
      {
        'lesson_id': lessonId,
        'draft_text': draftText,
        'submitted_utc': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> openLessonAndSaveStep(String lessonId, int stepIndex) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = await getLessonProgress(lessonId);
    final completedSteps = {...existing.completedSteps, stepIndex}.toList()..sort();
    final newStatus =
        existing.status == 'completed' ? 'completed' : 'in_progress';

    await db.insert(
      'lesson_progress',
      {
        'lesson_id': lessonId,
        'status': newStatus,
        'current_step_index': stepIndex,
        'completed_steps_json': jsonEncode(completedSteps),
        'exercise_score_percent': existing.exerciseScorePercent,
        'speaking_completed': existing.speakingCompleted ? 1 : 0,
        'writing_completed': existing.writingCompleted ? 1 : 0,
        'homework_done_json': jsonEncode(existing.homeworkDone),
        'last_opened_utc': now,
        'completed_at_utc': existing.completedAtUtc,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await db.update(
      'user_profile',
      {'last_lesson_id': lessonId, 'updated_utc': now},
      where: 'id = 1',
    );
  }

  Future<LessonProgress> updateLessonProgress({
    required String lessonId,
    double? exerciseScorePercent,
    bool? speakingCompleted,
    bool? writingCompleted,
    List<int>? homeworkDone,
    bool markCompletedIfReady = false,
  }) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    final prev = await getLessonProgress(lessonId);

    // Keep the best exercise score; don't inflate XP on repeat attempts.
    final bestScore = exerciseScorePercent == null
        ? prev.exerciseScorePercent
        : (exerciseScorePercent > prev.exerciseScorePercent
            ? exerciseScorePercent
            : prev.exerciseScorePercent);
    final speaking = speakingCompleted ?? prev.speakingCompleted;
    final writing = writingCompleted ?? prev.writingCompleted;
    final hw = homeworkDone ?? prev.homeworkDone;

    final mastered = bestScore >= 80 && speaking && writing;
    final isNowCompleted =
        prev.status == 'completed' || (markCompletedIfReady && mastered);

    await db.insert(
      'lesson_progress',
      {
        'lesson_id': lessonId,
        'status': isNowCompleted ? 'completed' : 'in_progress',
        'current_step_index': prev.currentStepIndex,
        'completed_steps_json': jsonEncode(prev.completedSteps),
        'exercise_score_percent': bestScore,
        'speaking_completed': speaking ? 1 : 0,
        'writing_completed': writing ? 1 : 0,
        'homework_done_json': jsonEncode(hw),
        'last_opened_utc': now,
        'completed_at_utc':
            isNowCompleted ? (prev.completedAtUtc ?? now) : null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    if (prev.status != 'completed' && isNowCompleted) {
      await _recordDailyActivity(minutes: 12, lessons: 1, xp: 50);
      // Enqueue lesson vocabulary into SRS immediately
      final vocab = await getLessonVocabulary(lessonId);
      int newlyAdded = 0;
      for (final v in vocab) {
        final exists = await db.query('vocabulary_srs',
            where: 'vocab_id = ?', whereArgs: [v.vocabId]);
        if (exists.isEmpty) {
          await db.insert('vocabulary_srs', {
            'vocab_id': v.vocabId,
            'step': 1,
            'mastery_score': 40,
            'next_review_utc':
                DateTime.now().toUtc().add(const Duration(days: 1)).toIso8601String(),
            'last_reviewed_utc': now,
          });
          newlyAdded++;
        }
      }
      if (newlyAdded > 0) {
        await _recordDailyActivity(words: newlyAdded);
      }
    }

    return getLessonProgress(lessonId);
  }

  Future<List<String>> getVocabularyTopics({String? levelCode}) async {
    final db = await _db;
    final rows = await db.rawQuery(
      levelCode == null || levelCode == 'ALL'
          ? 'SELECT DISTINCT topic FROM vocabulary ORDER BY topic ASC'
          : 'SELECT DISTINCT topic FROM vocabulary WHERE level_code = ? ORDER BY topic ASC',
      levelCode == null || levelCode == 'ALL' ? null : [levelCode],
    );
    return rows.map((r) => r['topic'] as String).toList();
  }

  Future<List<VocabularyItem>> searchVocabulary({
    String levelCode = 'ALL',
    String topic = 'ALL',
    String statusFilter = 'all', // all, mastered, unlearned, due
    String search = '',
    int limit = 80,
    int offset = 0,
  }) async {
    final db = await _db;
    final where = <String>[];
    final args = <Object?>[];

    if (levelCode != 'ALL') {
      where.add('v.level_code = ?');
      args.add(levelCode);
    }
    if (topic != 'ALL') {
      where.add('v.topic = ?');
      args.add(topic);
    }
    if (search.trim().isNotEmpty) {
      where.add('(v.en LIKE ? OR v.uz LIKE ?)');
      final q = '%${search.trim()}%';
      args.addAll([q, q]);
    }
    if (statusFilter == 'mastered') {
      where.add('COALESCE(vs.mastery_score, 0) >= 80');
    } else if (statusFilter == 'unlearned') {
      where.add('vs.vocab_id IS NULL');
    } else if (statusFilter == 'due') {
      where.add('vs.next_review_utc IS NOT NULL AND vs.next_review_utc <= ?');
      args.add(DateTime.now().toUtc().toIso8601String());
    }

    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.rawQuery('''
      SELECT v.*, vs.step as srs_step, vs.mastery_score, vs.next_review_utc, vs.last_reviewed_utc
      FROM vocabulary v
      LEFT JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
      $whereClause
      ORDER BY v.level_code ASC, v.vocab_id ASC
      LIMIT ? OFFSET ?
    ''', [...args, limit, offset]);

    return rows.map(VocabularyItem.fromMap).toList();
  }

  Future<List<VocabularyItem>> getDueSrsVocabulary({int limit = 30}) async {
    final db = await _db;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final rows = await db.rawQuery('''
      SELECT v.*, vs.step as srs_step, vs.mastery_score, vs.next_review_utc, vs.last_reviewed_utc
      FROM vocabulary v
      JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
      WHERE vs.next_review_utc IS NULL OR vs.next_review_utc <= ?
      ORDER BY vs.next_review_utc ASC
      LIMIT ?
    ''', [nowIso, limit]);
    if (rows.isNotEmpty) return rows.map(VocabularyItem.fromMap).toList();

    // If user hasn't reviewed any words yet, seed with current level's first words
    final profile = await getProfile();
    final fallback = await db.rawQuery('''
      SELECT v.*, 0 as srs_step, 0 as mastery_score, NULL as next_review_utc, NULL as last_reviewed_utc
      FROM vocabulary v
      LEFT JOIN vocabulary_srs vs ON vs.vocab_id = v.vocab_id
      WHERE v.level_code = ? AND vs.vocab_id IS NULL
      ORDER BY v.vocab_id ASC
      LIMIT ?
    ''', [profile.currentLevel, 10]);
    return fallback.map(VocabularyItem.fromMap).toList();
  }

  Future<SrsCalculationResult> recordSrsReview(
    VocabularyItem item,
    SrsRating rating,
  ) async {
    final db = await _db;
    final now = DateTime.now().toUtc();
    final calc = SrsService.calculateNext(
      currentStep: item.srsStep,
      currentMastery: item.masteryScore,
      rating: rating,
      nowUtc: now,
    );

    final isNew = item.lastReviewedUtc == null;
    await db.insert(
      'vocabulary_srs',
      {
        'vocab_id': item.vocabId,
        'step': calc.nextStep,
        'mastery_score': calc.nextMasteryScore,
        'next_review_utc': calc.nextReviewUtc.toIso8601String(),
        'last_reviewed_utc': now.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await _recordDailyActivity(
      minutes: 1,
      words: isNew ? 1 : 0,
      xp: 5,
    );
    return calc;
  }

  Future<List<GrammarTopic>> getGrammarTopics({
    String levelCode = 'A1',
    String search = '',
    int limit = 200,
  }) async {
    final db = await _db;
    final where = <String>[];
    final args = <Object?>[];
    if (levelCode != 'ALL') {
      where.add('level_code = ?');
      args.add(levelCode);
    }
    if (search.trim().isNotEmpty) {
      where.add('(pattern LIKE ? OR explanation_uz LIKE ?)');
      final q = '%${search.trim()}%';
      args.addAll([q, q]);
    }
    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.rawQuery(
      'SELECT * FROM grammar_topics $whereSql ORDER BY grammar_id ASC LIMIT ?',
      [...args, limit],
    );
    return rows.map(GrammarTopic.fromMap).toList();
  }

  Future<AssessmentModel?> getAssessment(String assessmentId) async {
    final db = await _db;
    final rows = await db.query(
      'assessments',
      where: 'assessment_id = ?',
      whereArgs: [assessmentId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AssessmentModel.fromMap(rows.first);
  }

  Future<List<AssessmentModel>> getAssessments({String? type}) async {
    final db = await _db;
    final rows = await db.query(
      'assessments',
      where: type == null ? null : 'assessment_type = ?',
      whereArgs: type == null ? null : [type],
      orderBy: 'assessment_id ASC',
    );
    return rows.map(AssessmentModel.fromMap).toList();
  }

  /// Dynamically builds Vocabulary, Grammar, Listening, Reading, or General tests
  /// from real database records for any CEFR level.
  Future<AssessmentModel> buildFocusedAssessment({
    required String kind, // vocabulary | grammar | listening | reading | general
    required String levelCode,
  }) async {
    final db = await _db;
    final items = <AssessmentItem>[];

    if (kind == 'vocabulary') {
      final words = await db.rawQuery(
        'SELECT * FROM vocabulary WHERE level_code = ? ORDER BY RANDOM() LIMIT 40',
        [levelCode],
      );
      final pool = words.map(VocabularyItem.fromMap).toList();
      for (int i = 0; i < 10 && i < pool.length; i++) {
        final target = pool[i];
        final distractors = pool
            .where((w) => w.vocabId != target.vocabId)
            .take(3)
            .map((w) => w.uz)
            .toList();
        while (distractors.length < 3) {
          distractors.add('boshqa variant');
        }
        final opts = [target.uz, ...distractors]..shuffle();
        items.add(AssessmentItem(
          id: 'VOC_${target.vocabId}',
          type: 'multiple_choice',
          lessonId: target.lessonId,
          levelTag: levelCode,
          prompt: '"${target.en}" (${target.ipa}) so\'zining o\'zbekcha ma\'nosi nima?',
          options: opts,
          correctIndex: opts.indexOf(target.uz),
          points: 1,
          explanationUz: 'Misol: ${target.exampleEn} — ${target.exampleUz}',
        ));
      }
      return AssessmentModel(
        assessmentId: 'DYNAMIC_VOCAB_$levelCode',
        levelCode: levelCode,
        assessmentType: 'vocabulary_test',
        titleUz: '$levelCode Lug\'at testi',
        durationMinutes: 10,
        passPercent: 75,
        maxPoints: items.length,
        items: items,
      );
    }

    if (kind == 'grammar' || kind == 'general') {
      final exRows = await db.rawQuery(
        "SELECT * FROM exercises WHERE level_code = ? AND exercise_type IN ('multiple_choice', 'fill_in_blank') ORDER BY RANDOM() LIMIT 15",
        [levelCode],
      );
      for (final row in exRows) {
        final ex = ExerciseItem.fromMap(row);
        items.add(AssessmentItem(
          id: ex.exerciseId,
          type: ex.exerciseType,
          lessonId: ex.lessonId,
          levelTag: levelCode,
          prompt: ex.prompt,
          options: ex.options,
          correctIndex: ex.correctIndex,
          answer: ex.expectedAnswer,
          points: 1,
          explanationUz: ex.explanationUz,
        ));
      }
      return AssessmentModel(
        assessmentId: 'DYNAMIC_${kind.toUpperCase()}_$levelCode',
        levelCode: levelCode,
        assessmentType: '${kind}_test',
        titleUz: kind == 'grammar'
            ? '$levelCode Grammatika testi'
            : '$levelCode Umumiy bilim testi',
        durationMinutes: 15,
        passPercent: 75,
        maxPoints: items.length,
        items: items,
      );
    }

    // Listening or Reading comprehension test
    final lessons = await db.rawQuery(
      'SELECT * FROM lessons WHERE level_code = ? ORDER BY RANDOM() LIMIT 4',
      [levelCode],
    );
    for (final row in lessons) {
      final lesson = LessonDetail.fromMap(row);
      if (kind == 'listening') {
        final qs = (lesson.listening['questions'] as List?) ?? [];
        for (int i = 0; i < qs.length; i++) {
          final q = Map<String, dynamic>.from(qs[i] as Map);
          items.add(AssessmentItem(
            id: '${lesson.lessonId}_LQ$i',
            type: 'multiple_choice',
            lessonId: lesson.lessonId,
            levelTag: levelCode,
            prompt:
                '[${lesson.titleEn}]\nMatn: "${lesson.listening['script'] ?? ''}"\n\nSavol: ${q['q']}',
            options:
                (q['options'] as List?)?.map((e) => e.toString()).toList() ?? [],
            correctIndex: (q['correct_index'] as num?)?.toInt() ?? 0,
            points: 1,
            explanationUz: q['explanation_uz']?.toString() ?? '',
          ));
        }
      } else {
        final qs = [
          ...(lesson.reading['main_idea_questions'] as List? ?? []),
          ...(lesson.reading['specific_information_questions'] as List? ?? []),
        ];
        if (qs.isNotEmpty) {
          final q = Map<String, dynamic>.from(qs.first as Map);
          items.add(AssessmentItem(
            id: '${lesson.lessonId}_RQ0',
            type: 'fill_in_blank',
            lessonId: lesson.lessonId,
            levelTag: levelCode,
            prompt:
                '[${lesson.reading['title'] ?? lesson.titleEn}]\n${lesson.reading['text_en'] ?? ''}\n\nSavol: ${q['q']}',
            answer: q['answer']?.toString() ?? '',
            points: 1,
            explanationUz: "To'g'ri javob: ${q['answer']}",
          ));
        }
      }
    }

    return AssessmentModel(
      assessmentId: 'DYNAMIC_${kind.toUpperCase()}_$levelCode',
      levelCode: levelCode,
      assessmentType: '${kind}_test',
      titleUz: kind == 'listening'
          ? '$levelCode Tinglab tushunish (Listening) testi'
          : '$levelCode O\'qish (Reading) testi',
      durationMinutes: 15,
      passPercent: 75,
      maxPoints: items.length,
      items: items,
    );
  }

  Future<void> saveAssessmentAttempt({
    required AssessmentModel assessment,
    required int scorePoints,
    required int maxPoints,
    required double percent,
    required bool passed,
    required List<Map<String, dynamic>> answers,
    String? estimatedLevel,
  }) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();

    // Ensure dynamic assessment ID exists in assessments table if foreign-key referenced
    await db.insert(
      'assessments',
      {
        'assessment_id': assessment.assessmentId,
        'level_code': assessment.levelCode,
        'unit_id': assessment.unitId,
        'assessment_type': assessment.assessmentType,
        'duration_minutes': assessment.durationMinutes,
        'pass_percent': assessment.passPercent,
        'max_points': assessment.maxPoints,
        'items_json': '[]',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.insert('assessment_attempts', {
      'assessment_id': assessment.assessmentId,
      'score_points': scorePoints,
      'max_points': maxPoints,
      'percent': percent,
      'passed': passed ? 1 : 0,
      'estimated_level': estimatedLevel,
      'answers_json': jsonEncode(answers),
      'attempted_at_utc': now,
    });

    await _recordDailyActivity(minutes: 5, xp: passed ? 35 : 15);

    if (estimatedLevel != null) {
      const order = ['A1', 'A2', 'B1', 'B2', 'C1'];
      final idx = order.indexOf(estimatedLevel);
      if (idx >= 0) {
        final unlocked = order.sublist(0, idx + 1);
        await updateProfile(
          currentLevel: estimatedLevel,
          unlockedLevels: unlocked,
        );
      }
    } else if (assessment.assessmentType == 'level_final_test' &&
        passed &&
        assessment.levelCode != null) {
      const order = ['A1', 'A2', 'B1', 'B2', 'C1'];
      final idx = order.indexOf(assessment.levelCode!);
      if (idx >= 0 && idx + 1 < order.length) {
        final profile = await getProfile();
        final nextLv = order[idx + 1];
        final unlocked = {...profile.unlockedLevels, nextLv}.toList();
        await updateProfile(
          currentLevel: nextLv,
          unlockedLevels: unlocked,
        );
      }
    }
  }

  Future<List<AssessmentAttempt>> getAssessmentAttempts({int limit = 30}) async {
    final db = await _db;
    final rows = await db.query(
      'assessment_attempts',
      orderBy: 'attempt_id DESC',
      limit: limit,
    );
    return rows.map(AssessmentAttempt.fromMap).toList();
  }

  Future<List<AiChatMessage>> getChatHistory({String? roleplayId}) async {
    final db = await _db;
    final rows = await db.query(
      'ai_tutor_messages',
      where: roleplayId == null ? 'roleplay_id IS NULL' : 'roleplay_id = ?',
      whereArgs: roleplayId == null ? null : [roleplayId],
      orderBy: 'id ASC',
      limit: 100,
    );
    return rows.map(AiChatMessage.fromMap).toList();
  }

  Future<void> saveChatMessage({
    String? lessonId,
    String? roleplayId,
    required String sender,
    required String messageText,
    String? feedbackUz,
  }) async {
    final db = await _db;
    await db.insert('ai_tutor_messages', {
      'lesson_id': lessonId,
      'roleplay_id': roleplayId,
      'sender': sender,
      'message_text': messageText,
      'correction_json': feedbackUz == null
          ? null
          : jsonEncode({'feedback_uz': feedbackUz}),
      'created_utc': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<String>> getWeakAreaRecommendations() async {
    final db = await _db;
    final recs = <String>[];

    final lowLessons = await db.rawQuery('''
      SELECT l.lesson_id, l.title_uz, lp.exercise_score_percent
      FROM lesson_progress lp
      JOIN lessons l ON l.lesson_id = lp.lesson_id
      WHERE lp.exercise_score_percent > 0 AND lp.exercise_score_percent < 80
      ORDER BY lp.exercise_score_percent ASC
      LIMIT 3
    ''');
    for (final row in lowLessons) {
      recs.add(
          '${row['lesson_id']} (${row['title_uz']}): mashq natijasi ${(row['exercise_score_percent'] as num).round()}% — qayta mashq qilish tavsiya etiladi.');
    }

    final weakWords = await db.rawQuery('''
      SELECT v.en, v.uz, vs.mastery_score
      FROM vocabulary_srs vs
      JOIN vocabulary v ON v.vocab_id = vs.vocab_id
      WHERE vs.mastery_score < 50
      ORDER BY vs.mastery_score ASC
      LIMIT 5
    ''');
    if (weakWords.isNotEmpty) {
      final list = weakWords.map((w) => '${w['en']} (${w['uz']})').join(', ');
      recs.add('Takrorlash kerak bo\'lgan so\'zlar: $list.');
    }

    if (recs.isEmpty) {
      final profile = await getProfile();
      recs.add(
          'Hozircha zaif nuqtalar aniqlanmadi. ${profile.currentLevel} darajasidagi keyingi darsni davom ettiring va SRS takrorlashdan foydalaning!');
    }
    return recs;
  }

  Future<String> exportUserBackup() async {
    final db = await _db;
    return BackupService.exportProgressJson(db);
  }

  Future<int> importUserBackup(String jsonString) async {
    final db = await _db;
    return BackupService.importProgressJson(db, jsonString);
  }
}
