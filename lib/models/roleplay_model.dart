import 'dart:convert';

class TutorReply {
  final String englishReply;
  final String uzbekFeedback;
  final bool usedOnlineModel;

  const TutorReply({
    required this.englishReply,
    required this.uzbekFeedback,
    required this.usedOnlineModel,
  });
}

class AiRoleplay {
  final String roleplayId;
  final String lessonId;
  final String levelCode;
  final String scenario;
  final String aiRole;
  final String learnerRole;
  final String goal;
  final String difficulty;
  final List<String> usefulExpressions;
  final List<String> completionCriteria;
  final Map<String, String> feedbackRubric;

  const AiRoleplay({
    required this.roleplayId,
    required this.lessonId,
    required this.levelCode,
    required this.scenario,
    required this.aiRole,
    required this.learnerRole,
    required this.goal,
    required this.difficulty,
    required this.usefulExpressions,
    required this.completionCriteria,
    required this.feedbackRubric,
  });

  factory AiRoleplay.fromMap(Map<String, dynamic> map) {
    List<String> list(String? raw) {
      try {
        final d = jsonDecode(raw ?? '[]');
        if (d is List) return d.map((e) => e.toString()).toList();
      } catch (_) {}
      return const [];
    }

    Map<String, String> rubric = {};
    try {
      final d = jsonDecode(map['feedback_rubric_json'] as String? ?? '{}');
      if (d is Map) {
        rubric = d.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}

    return AiRoleplay(
      roleplayId: map['roleplay_id'] as String? ?? '',
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      scenario: map['scenario'] as String? ?? '',
      aiRole: map['ai_role'] as String? ?? '',
      learnerRole: map['learner_role'] as String? ?? '',
      goal: map['goal'] as String? ?? '',
      difficulty: map['difficulty'] as String? ?? 'easy',
      usefulExpressions: list(map['useful_expressions_json'] as String?),
      completionCriteria: list(map['completion_criteria_json'] as String?),
      feedbackRubric: rubric,
    );
  }
}

class AiTutorTask {
  final String lessonId;
  final String levelCode;
  final String targetGrammar;
  final List<String> targetVocabulary;
  final String conversationTask;

  const AiTutorTask({
    required this.lessonId,
    required this.levelCode,
    required this.targetGrammar,
    required this.targetVocabulary,
    required this.conversationTask,
  });

  factory AiTutorTask.fromMap(Map<String, dynamic> map) {
    List<String> vocab = [];
    try {
      final d = jsonDecode(map['target_vocabulary_json'] as String? ?? '[]');
      if (d is List) vocab = d.map((e) => e.toString()).toList();
    } catch (_) {}
    return AiTutorTask(
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      targetGrammar: map['target_grammar'] as String? ?? '',
      targetVocabulary: vocab,
      conversationTask: map['conversation_task'] as String? ?? '',
    );
  }
}

class AiChatMessage {
  final int? id;
  final String? lessonId;
  final String? roleplayId;
  final String sender; // 'user' | 'tutor'
  final String messageText;
  final String? feedbackUz;
  final String createdUtc;

  const AiChatMessage({
    this.id,
    this.lessonId,
    this.roleplayId,
    required this.sender,
    required this.messageText,
    this.feedbackUz,
    required this.createdUtc,
  });

  factory AiChatMessage.fromMap(Map<String, dynamic> map) {
    String? fb;
    try {
      final raw = map['correction_json'] as String?;
      if (raw != null && raw.isNotEmpty) {
        final d = jsonDecode(raw);
        if (d is Map && d['feedback_uz'] != null) {
          fb = d['feedback_uz'].toString();
        }
      }
    } catch (_) {}
    return AiChatMessage(
      id: (map['id'] as num?)?.toInt(),
      lessonId: map['lesson_id'] as String?,
      roleplayId: map['roleplay_id'] as String?,
      sender: map['sender'] as String? ?? 'tutor',
      messageText: map['message_text'] as String? ?? '',
      feedbackUz: fb,
      createdUtc: map['created_utc'] as String? ?? '',
    );
  }
}
