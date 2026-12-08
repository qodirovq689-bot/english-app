import 'dart:convert';

class ExerciseItem {
  final String exerciseId;
  final String lessonId;
  final String levelCode;
  final String exerciseType; // multiple_choice, fill_in_blank, sentence_building, translation
  final int sortOrder;
  final Map<String, dynamic> payload;

  const ExerciseItem({
    required this.exerciseId,
    required this.lessonId,
    required this.levelCode,
    required this.exerciseType,
    required this.sortOrder,
    required this.payload,
  });

  String get prompt {
    switch (exerciseType) {
      case 'multiple_choice':
        return payload['q']?.toString() ?? '';
      case 'fill_in_blank':
        return payload['sentence']?.toString() ?? '';
      case 'sentence_building':
        return 'So\'zlardan to\'g\'ri gap tuzing:';
      case 'translation':
        final dir = payload['direction']?.toString() == 'uz-en'
            ? "Ingliz tiliga tarjima qiling:"
            : "O'zbek tiliga tarjima qiling:";
        return "$dir\n${payload['source'] ?? ''}";
      default:
        return '';
    }
  }

  List<String> get options =>
      (payload['options'] as List?)?.map((e) => e.toString()).toList() ??
      const [];

  int get correctIndex => (payload['correct_index'] as num?)?.toInt() ?? 0;

  List<String> get words =>
      (payload['words'] as List?)?.map((e) => e.toString()).toList() ?? const [];

  String get expectedAnswer {
    if (exerciseType == 'multiple_choice') {
      final opts = options;
      if (correctIndex >= 0 && correctIndex < opts.length) {
        return opts[correctIndex];
      }
      return '';
    }
    return payload['answer']?.toString() ?? '';
  }

  String get explanationUz => payload['explanation_uz']?.toString() ?? '';

  factory ExerciseItem.fromMap(Map<String, dynamic> map) {
    Map<String, dynamic> p = {};
    try {
      final decoded = jsonDecode(map['payload_json'] as String? ?? '{}');
      if (decoded is Map) p = Map<String, dynamic>.from(decoded);
    } catch (_) {}

    return ExerciseItem(
      exerciseId: map['exercise_id'] as String? ?? '',
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      exerciseType: map['exercise_type'] as String? ?? 'multiple_choice',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      payload: p,
    );
  }
}
