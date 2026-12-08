import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/roleplay_model.dart';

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

class AiTutorService {
  static const _apiKeyStorageKey = 'ai_tutor_api_key';
  static const _endpointStorageKey = 'ai_tutor_endpoint';
  static const _modelStorageKey = 'ai_tutor_model';

  final FlutterSecureStorage _storage;
  final http.Client _client;

  AiTutorService({
    FlutterSecureStorage? storage,
    http.Client? client,
  })  : _storage = storage ?? const FlutterSecureStorage(),
        _client = client ?? http.Client();

  Future<String?> getApiKey() => _storage.read(key: _apiKeyStorageKey);

  Future<void> saveApiConfig({
    required String apiKey,
    String endpoint = 'https://api.openai.com/v1/chat/completions',
    String model = 'gpt-4o-mini',
  }) async {
    if (apiKey.trim().isEmpty) {
      await _storage.delete(key: _apiKeyStorageKey);
    } else {
      await _storage.write(key: _apiKeyStorageKey, value: apiKey.trim());
    }
    await _storage.write(key: _endpointStorageKey, value: endpoint.trim());
    await _storage.write(key: _modelStorageKey, value: model.trim());
  }

  Future<Map<String, String>> getApiConfig() async {
    final key = await _storage.read(key: _apiKeyStorageKey) ?? '';
    final endpoint = await _storage.read(key: _endpointStorageKey) ??
        'https://api.openai.com/v1/chat/completions';
    final model = await _storage.read(key: _modelStorageKey) ?? 'gpt-4o-mini';
    return {'apiKey': key, 'endpoint': endpoint, 'model': model};
  }

  Future<TutorReply> generateReply({
    required String userMessage,
    required String cefrLevel,
    AiRoleplay? roleplay,
    AiTutorTask? task,
  }) async {
    final config = await getApiConfig();
    final apiKey = config['apiKey'] ?? '';

    if (apiKey.isNotEmpty) {
      try {
        final online = await _callOnlineTutor(
          userMessage: userMessage,
          cefrLevel: cefrLevel,
          roleplay: roleplay,
          task: task,
          apiKey: apiKey,
          endpoint: config['endpoint']!,
          model: config['model']!,
        );
        if (online != null) return online;
      } catch (_) {
        // Fallback seamlessly to offline tutor when offline or API error occurs.
      }
    }

    return buildOfflineReply(
      userMessage: userMessage,
      cefrLevel: cefrLevel,
      roleplay: roleplay,
      task: task,
    );
  }

  Future<TutorReply?> _callOnlineTutor({
    required String userMessage,
    required String cefrLevel,
    required AiRoleplay? roleplay,
    required AiTutorTask? task,
    required String apiKey,
    required String endpoint,
    required String model,
  }) async {
    final systemPrompt = StringBuffer()
      ..writeln(
          'You are a patient English tutor for Uzbek-speaking learners at CEFR level $cefrLevel.')
      ..writeln(
          'Keep your English reply short and appropriate for $cefrLevel. Correct at most 2 grammar/vocabulary mistakes gently.')
      ..writeln(
          'Return strict JSON: {"english_reply": "...", "uzbek_feedback": "..."}.');
    if (roleplay != null) {
      systemPrompt.writeln(
          'Roleplay scenario: ${roleplay.scenario}. Your role: ${roleplay.aiRole}. Learner role: ${roleplay.learnerRole}. Goal: ${roleplay.goal}.');
    }
    if (task != null) {
      systemPrompt.writeln(
          'Target grammar: ${task.targetGrammar}. Target vocab: ${task.targetVocabulary.join(", ")}.');
    }

    final response = await _client
        .post(
          Uri.parse(endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            'model': model,
            'messages': [
              {'role': 'system', 'content': systemPrompt.toString()},
              {'role': 'user', 'content': userMessage},
            ],
            'temperature': 0.6,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List?;
    if (choices == null || choices.isEmpty) return null;
    final content =
        choices.first['message']?['content']?.toString().trim() ?? '';
    if (content.isEmpty) return null;

    try {
      final parsed = jsonDecode(content) as Map<String, dynamic>;
      return TutorReply(
        englishReply: parsed['english_reply']?.toString() ?? content,
        uzbekFeedback: parsed['uzbek_feedback']?.toString() ?? '',
        usedOnlineModel: true,
      );
    } catch (_) {
      return TutorReply(
        englishReply: content,
        uzbekFeedback: 'Onlayn AI ustoz javobi (API orqali).',
        usedOnlineModel: true,
      );
    }
  }

  /// Pure offline rule-based tutor tailored for Uzbek learners of English.
  static TutorReply buildOfflineReply({
    required String userMessage,
    required String cefrLevel,
    AiRoleplay? roleplay,
    AiTutorTask? task,
  }) {
    final text = userMessage.trim();
    final lower = text.toLowerCase();
    final corrections = <String>[];

    // Common Uzbek-learner error patterns
    if (RegExp(r'\bi\s+fine\b').hasMatch(lower) ||
        RegExp(r'\bi\s+good\b').hasMatch(lower) ||
        RegExp(r'\bi\s+student\b').hasMatch(lower)) {
      corrections.add(
          "\"to be\" fe'lini unutmang: \"I fine\" emas, \"I'm fine\" yoki \"I am a student\" deng.");
    }
    if (RegExp(r'\bi\s+am\s+agree\b').hasMatch(lower)) {
      corrections.add(
          "\"I am agree\" emas, \"I agree\" deb aytiladi (\"agree\" holat fe'li).");
    }
    if (RegExp(r'\b(he|she|it)\s+(go|like|work|have|do|live)\b')
        .hasMatch(lower)) {
      corrections.add(
          "Present Simple da he/she/it bilan fe'lga -s/-es qo'shiladi (masalan: she works, he goes, she has).");
    }
    if (RegExp(r'\b(he|she|it)\s+don\'?t\b').hasMatch(lower)) {
      corrections.add(
          "He/she/it uchun inkor shaklda \"don't\" emas, \"doesn't\" ishlatiladi.");
    }
    if (RegExp(r'\bfor\s+to\b').hasMatch(lower)) {
      corrections.add(
          "\"for to\" birga ishlatilmaydi; maqsad uchun faqat \"to + verb\" ishlating.");
    }
    if (text.isNotEmpty &&
        text[0] == text[0].toLowerCase() &&
        RegExp(r'[a-z]').hasMatch(text[0])) {
      corrections.add("Gapni bosh harf bilan boshlashga e'tibor bering.");
    }

    String englishReply;
    if (roleplay != null) {
      final usedTarget = roleplay.usefulExpressions
          .where((e) => lower.contains(e.toLowerCase().split(' ').first))
          .toList();
      final nextExpr = roleplay.usefulExpressions.isNotEmpty
          ? roleplay.usefulExpressions.first
          : 'Can you tell me more?';
      if (lower.contains('bye') || lower.contains('thank')) {
        englishReply =
            'Great job in this roleplay (${roleplay.scenario})! Thank you and goodbye! Would you like to try another scene?';
      } else if (usedTarget.isNotEmpty) {
        englishReply =
            'Well said! As ${roleplay.aiRole}, I understand you clearly. Now try to continue toward the goal: ${roleplay.goal}.';
      } else {
        englishReply =
            'I am your ${roleplay.aiRole}. Good start! Try using a phrase like "$nextExpr" in your next reply.';
      }
    } else if (lower.contains('hello') ||
        lower.contains('hi') ||
        lower.contains('morning')) {
      englishReply = cefrLevel == 'A1'
          ? 'Hello! Nice to meet you. How are you today?'
          : 'Hello! Great to chat with you at $cefrLevel level. What would you like to practice today?';
    } else if (lower.contains('how are you')) {
      englishReply = "I'm doing great, thank you! And how are you today?";
    } else if (lower.contains('my name')) {
      englishReply = 'Nice to meet you! Where are you from, and what do you do?';
    } else if (lower.split(RegExp(r'\s+')).length < 3) {
      englishReply =
          'Good try! Can you write a full sentence? For example, practice ${task?.targetGrammar ?? 'a complete subject + verb sentence'}.';
    } else {
      final vocabHint = (task != null && task.targetVocabulary.isNotEmpty)
          ? ' Try adding "${task.targetVocabulary.first}" in your next sentence.'
          : '';
      englishReply =
          'Nice sentence! Keep practicing at $cefrLevel level.$vocabHint Tell me a bit more!';
    }

    final feedbackUz = corrections.isEmpty
        ? 'Oflayn AI ustoz ($cefrLevel): Jumingiz tushunarli! Yangi so\'z va iboralarni qo\'llashda davom eting.'
        : 'Tuzatishlar:\n• ${corrections.take(2).join('\n• ')}';

    return TutorReply(
      englishReply: englishReply,
      uzbekFeedback: feedbackUz,
      usedOnlineModel: false,
    );
  }
}
