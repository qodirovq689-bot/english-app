import 'dart:convert';

List<dynamic> _decodeList(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded : const [];
  } catch (_) {
    return const [];
  }
}

Map<String, dynamic> _decodeMap(String? raw) {
  if (raw == null || raw.isEmpty) return const {};
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic>
        ? decoded
        : Map<String, dynamic>.from(decoded as Map);
  } catch (_) {
    return const {};
  }
}

class LessonSummaryInfo {
  final String lessonId;
  final String levelCode;
  final String unitId;
  final int lessonNumber;
  final String titleEn;
  final String titleUz;
  final String topic;
  final int durationMinutes;
  final String status;
  final double exerciseScorePercent;
  final int currentStepIndex;

  const LessonSummaryInfo({
    required this.lessonId,
    required this.levelCode,
    required this.unitId,
    required this.lessonNumber,
    required this.titleEn,
    required this.titleUz,
    required this.topic,
    required this.durationMinutes,
    this.status = 'not_started',
    this.exerciseScorePercent = 0,
    this.currentStepIndex = 0,
  });

  bool get isCompleted => status == 'completed';

  factory LessonSummaryInfo.fromMap(Map<String, dynamic> map) {
    return LessonSummaryInfo(
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      unitId: map['unit_id'] as String? ?? '',
      lessonNumber: (map['lesson_number'] as num?)?.toInt() ?? 1,
      titleEn: map['title_en'] as String? ?? '',
      titleUz: map['title_uz'] as String? ?? '',
      topic: map['topic'] as String? ?? '',
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 12,
      status: map['progress_status'] as String? ?? 'not_started',
      exerciseScorePercent:
          (map['exercise_score_percent'] as num?)?.toDouble() ?? 0,
      currentStepIndex: (map['current_step_index'] as num?)?.toInt() ?? 0,
    );
  }
}

class LessonDetail {
  final String lessonId;
  final String levelCode;
  final String unitId;
  final int lessonNumber;
  final String titleEn;
  final String titleUz;
  final String topic;
  final int durationMinutes;
  final String communicationOutcome;
  final List<Map<String, String>> learningObjectives;
  final List<String> prerequisites;
  final Map<String, dynamic> dialogue;
  final Map<String, dynamic> listening;
  final Map<String, dynamic> speaking;
  final Map<String, dynamic> reading;
  final Map<String, dynamic> writing;
  final Map<String, dynamic> lessonSummary;
  final List<String> homework;
  final Map<String, dynamic> assessmentRule;

  const LessonDetail({
    required this.lessonId,
    required this.levelCode,
    required this.unitId,
    required this.lessonNumber,
    required this.titleEn,
    required this.titleUz,
    required this.topic,
    required this.durationMinutes,
    required this.communicationOutcome,
    required this.learningObjectives,
    required this.prerequisites,
    required this.dialogue,
    required this.listening,
    required this.speaking,
    required this.reading,
    required this.writing,
    required this.lessonSummary,
    required this.homework,
    required this.assessmentRule,
  });

  String? get dialogueAudioAssetPath {
    final ref = dialogue['audio_asset_ref'] as Map<String, dynamic>? ??
        listening['audio_asset_ref'] as Map<String, dynamic>?;
    final file = ref?['file'] as String?;
    if (file == null || file.isEmpty) {
      return 'assets/audio/mp3/$levelCode/${lessonId}_dialogue.mp3';
    }
    return 'assets/audio/mp3/$levelCode/$file';
  }

  String? get readingAudioAssetPath {
    final ref = reading['audio_asset_ref'] as Map<String, dynamic>?;
    final file = ref?['file'] as String?;
    if (file == null || file.isEmpty) {
      return 'assets/audio/mp3/$levelCode/${lessonId}_reading.mp3';
    }
    return 'assets/audio/mp3/$levelCode/$file';
  }

  factory LessonDetail.fromMap(Map<String, dynamic> map) {
    final objRaw = _decodeList(map['learning_objectives_json'] as String?);
    final objectives = objRaw
        .whereType<Map>()
        .map((e) => {
              'en': (e['en'] ?? '').toString(),
              'uz': (e['uz'] ?? '').toString(),
            })
        .toList();

    final prereqRaw = _decodeList(map['prerequisites_json'] as String?);
    final hwRaw = _decodeList(map['homework_json'] as String?);

    return LessonDetail(
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      unitId: map['unit_id'] as String? ?? '',
      lessonNumber: (map['lesson_number'] as num?)?.toInt() ?? 1,
      titleEn: map['title_en'] as String? ?? '',
      titleUz: map['title_uz'] as String? ?? '',
      topic: map['topic'] as String? ?? '',
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 12,
      communicationOutcome: map['communication_outcome'] as String? ?? '',
      learningObjectives: objectives,
      prerequisites: prereqRaw.map((e) => e.toString()).toList(),
      dialogue: _decodeMap(map['dialogue_json'] as String?),
      listening: _decodeMap(map['listening_json'] as String?),
      speaking: _decodeMap(map['speaking_json'] as String?),
      reading: _decodeMap(map['reading_json'] as String?),
      writing: _decodeMap(map['writing_json'] as String?),
      lessonSummary: _decodeMap(map['lesson_summary_json'] as String?),
      homework: hwRaw.map((e) => e.toString()).toList(),
      assessmentRule: _decodeMap(map['assessment_rule_json'] as String?),
    );
  }
}

class LessonProgress {
  final String lessonId;
  final String status;
  final int currentStepIndex;
  final List<int> completedSteps;
  final double exerciseScorePercent;
  final bool speakingCompleted;
  final bool writingCompleted;
  final List<int> homeworkDone;
  final String? lastOpenedUtc;
  final String? completedAtUtc;

  const LessonProgress({
    required this.lessonId,
    this.status = 'not_started',
    this.currentStepIndex = 0,
    this.completedSteps = const [],
    this.exerciseScorePercent = 0,
    this.speakingCompleted = false,
    this.writingCompleted = false,
    this.homeworkDone = const [],
    this.lastOpenedUtc,
    this.completedAtUtc,
  });

  bool get isMastered =>
      exerciseScorePercent >= 80 && speakingCompleted && writingCompleted;

  factory LessonProgress.fromMap(Map<String, dynamic> map) {
    final steps = _decodeList(map['completed_steps_json'] as String?)
        .map((e) => (e as num).toInt())
        .toList();
    final hw = _decodeList(map['homework_done_json'] as String?)
        .map((e) => (e as num).toInt())
        .toList();
    return LessonProgress(
      lessonId: map['lesson_id'] as String? ?? '',
      status: map['status'] as String? ?? 'not_started',
      currentStepIndex: (map['current_step_index'] as num?)?.toInt() ?? 0,
      completedSteps: steps,
      exerciseScorePercent:
          (map['exercise_score_percent'] as num?)?.toDouble() ?? 0,
      speakingCompleted: (map['speaking_completed'] as num?)?.toInt() == 1,
      writingCompleted: (map['writing_completed'] as num?)?.toInt() == 1,
      homeworkDone: hw,
      lastOpenedUtc: map['last_opened_utc'] as String?,
      completedAtUtc: map['completed_at_utc'] as String?,
    );
  }
}
