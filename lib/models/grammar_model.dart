import 'dart:convert';

class GrammarTopic {
  final String grammarId;
  final String lessonId;
  final String levelCode;
  final String pattern;
  final String explanationUz;
  final Map<String, dynamic> forms;
  final List<Map<String, String>> examples;
  final List<Map<String, String>> commonMistakes;
  final List<Map<String, String>> practice;

  const GrammarTopic({
    required this.grammarId,
    required this.lessonId,
    required this.levelCode,
    required this.pattern,
    required this.explanationUz,
    required this.forms,
    required this.examples,
    required this.commonMistakes,
    required this.practice,
  });

  factory GrammarTopic.fromMap(Map<String, dynamic> map) {
    Map<String, dynamic> formsMap = {};
    try {
      final d = jsonDecode(map['forms_json'] as String? ?? '{}');
      if (d is Map) formsMap = Map<String, dynamic>.from(d);
    } catch (_) {}

    List<Map<String, String>> parseList(String? raw) {
      try {
        final d = jsonDecode(raw ?? '[]');
        if (d is List) {
          return d
              .whereType<Map>()
              .map((m) => m.map((k, v) => MapEntry(k.toString(), v.toString())))
              .toList();
        }
      } catch (_) {}
      return const [];
    }

    return GrammarTopic(
      grammarId: map['grammar_id'] as String? ?? '',
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      pattern: map['pattern'] as String? ?? '',
      explanationUz: map['explanation_uz'] as String? ?? '',
      forms: formsMap,
      examples: parseList(map['examples_json'] as String?),
      commonMistakes: parseList(map['common_mistakes_json'] as String?),
      practice: parseList(map['practice_json'] as String?),
    );
  }
}
