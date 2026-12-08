import 'package:flutter_test/flutter_test.dart';
import 'package:english_learning_app/services/ai_tutor_service.dart';
import 'package:english_learning_app/services/srs_service.dart';

void main() {
  group('SrsService', () {
    test('easy rating advances step and increases mastery', () {
      final now = DateTime.utc(2026, 12, 7, 10, 0);
      final res = SrsService.calculateNext(
        currentStep: 0,
        currentMastery: 20,
        rating: SrsRating.easy,
        nowUtc: now,
      );
      expect(res.nextStep, 1);
      expect(res.nextMasteryScore, 45);
      expect(res.interval, const Duration(days: 1));
      expect(res.nextReviewUtc, now.add(const Duration(days: 1)));
    });

    test('forgot rating resets step to 0 and schedules 10 minutes', () {
      final now = DateTime.utc(2026, 12, 7, 10, 0);
      final res = SrsService.calculateNext(
        currentStep: 4,
        currentMastery: 70,
        rating: SrsRating.forgot,
        nowUtc: now,
      );
      expect(res.nextStep, 0);
      expect(res.nextMasteryScore, 50);
      expect(res.interval, const Duration(minutes: 10));
    });
  });

  group('AiTutorService offline engine', () {
    test('detects Uzbek learner missing to-be error', () {
      final reply = AiTutorService.buildOfflineReply(
        userMessage: 'I fine today',
        cefrLevel: 'A1',
      );
      expect(reply.usedOnlineModel, isFalse);
      expect(reply.uzbekFeedback.toLowerCase(), contains('to be'));
    });

    test('detects third person singular -s omission', () {
      final reply = AiTutorService.buildOfflineReply(
        userMessage: 'She work at school',
        cefrLevel: 'A1',
      );
      expect(reply.uzbekFeedback, contains('-s/-es'));
    });
  });
}
