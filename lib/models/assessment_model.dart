import 'dart:convert';

class AssessmentItem {
  final String id;
  final String type; // multiple_choice, fill_in_blank, sentence_building
  final String lessonId;
  final String? levelTag;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String answer;
  final List<String> words;
  final int points;
  final String explanationUz;

  const AssessmentItem({
    required this.id,
    required this.type,
    required this.lessonId,
    this.levelTag,
    required this.prompt,
    this.options = const [],
    this.correctIndex = 0,
    this.answer = '',
    this.words = const [],
    this.points = 1,
    this.explanationUz = '',
  });

  String get expectedAnswer {
    if (type == 'multiple_choice') {
      return (correctIndex >= 0 && correctIndex < options.length)
          ? options[correctIndex]
          : '';
    }
    return answer;
  }

  factory AssessmentItem.fromJson(Map<String, dynamic> json) {
    return AssessmentItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'multiple_choice',
      lessonId: json['lesson_id']?.toString() ?? '',
      levelTag: json['level_tag']?.toString(),
      prompt: json['q']?.toString() ?? json['sentence']?.toString() ?? '',
      options: (json['options'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      correctIndex: (json['correct_index'] as num?)?.toInt() ?? 0,
      answer: json['answer']?.toString() ?? '',
      words:
          (json['words'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      points: (json['points'] as num?)?.toInt() ?? 1,
      explanationUz: json['explanation_uz']?.toString() ?? '',
    );
  }
}

class AssessmentModel {
  final String assessmentId;
  final String? levelCode;
  final String? unitId;
  final String assessmentType;
  final String titleUz;
  final int durationMinutes;
  final int? passPercent;
  final int maxPoints;
  final List<AssessmentItem> items;

  const AssessmentModel({
    required this.assessmentId,
    this.levelCode,
    this.unitId,
    required this.assessmentType,
    required this.titleUz,
    required this.durationMinutes,
    this.passPercent,
    required this.maxPoints,
    required this.items,
  });

  factory AssessmentModel.fromMap(Map<String, dynamic> map) {
    List<AssessmentItem> parsed = [];
    try {
      final list = jsonDecode(map['items_json'] as String? ?? '[]') as List;
      parsed = list
          .whereType<Map>()
          .map((e) => AssessmentItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {}

    final id = map['assessment_id'] as String? ?? '';
    final type = map['assessment_type'] as String? ?? '';
    final lv = map['level_code'] as String?;
    final unitId = map['unit_id'] as String?;
    String title;
    if (type == 'placement_test') {
      title = 'Darajani aniqlash testi (Placement Test)';
    } else if (type == 'level_final_test') {
      title = '$lv daraja yakuniy testi';
    } else if (type == 'unit_quiz') {
      title = '${unitId ?? lv ?? ''} bo\'lim testi';
    } else {
      title = id;
    }

    final totalPts = (map['max_points'] as num?)?.toInt() ??
        parsed.fold<int>(0, (sum, item) => sum + item.points);

    return AssessmentModel(
      assessmentId: id,
      levelCode: lv,
      unitId: unitId,
      assessmentType: type,
      titleUz: title,
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 20,
      passPercent: (map['pass_percent'] as num?)?.toInt(),
      maxPoints: totalPts,
      items: parsed,
    );
  }
}

class AssessmentAttempt {
  final int attemptId;
  final String assessmentId;
  final int scorePoints;
  final int maxPoints;
  final double percent;
  final bool passed;
  final String? estimatedLevel;
  final List<Map<String, dynamic>> answers;
  final String attemptedAtUtc;

  const AssessmentAttempt({
    required this.attemptId,
    required this.assessmentId,
    required this.scorePoints,
    required this.maxPoints,
    required this.percent,
    required this.passed,
    this.estimatedLevel,
    this.answers = const [],
    required this.attemptedAtUtc,
  });

  factory AssessmentAttempt.fromMap(Map<String, dynamic> map) {
    List<Map<String, dynamic>> ans = [];
    try {
      final decoded = jsonDecode(map['answers_json'] as String? ?? '[]');
      if (decoded is List) {
        ans = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return AssessmentAttempt(
      attemptId: (map['attempt_id'] as num?)?.toInt() ?? 0,
      assessmentId: map['assessment_id'] as String? ?? '',
      scorePoints: (map['score_points'] as num?)?.toInt() ?? 0,
      maxPoints: (map['max_points'] as num?)?.toInt() ?? 0,
      percent: (map['percent'] as num?)?.toDouble() ?? 0,
      passed: (map['passed'] as num?)?.toInt() == 1,
      estimatedLevel: map['estimated_level'] as String?,
      answers: ans,
      attemptedAtUtc: map['attempted_at_utc'] as String? ?? '',
    );
  }
}
