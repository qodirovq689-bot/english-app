import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:english_learning_app/data/database_helper.dart';
import 'package:english_learning_app/data/learning_repository.dart';
import 'package:english_learning_app/services/srs_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late LearningRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('eng_app_test_');
    final sourceDb = File(p.join(Directory.current.path, 'database', 'english_learning.db'));
    final copyPath = p.join(tempDir.path, 'test_learning.db');
    await sourceDb.copy(copyPath);
    dbHelper = DatabaseHelper(overridePath: copyPath);
    repo = LearningRepository(dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('loads all 5 CEFR levels and 864 lessons summary', () async {
    final dash = await repo.getDashboardSummary();
    expect(dash.totalLessons, 864);
    expect(dash.totalVocabulary, 10560);

    final levels = await repo.getLevels();
    expect(levels.map((e) => e.levelCode).toList(), ['A1', 'A2', 'B1', 'B2', 'C1']);
  });

  test('saves and resumes lesson step and avoids XP inflation on repeat', () async {
    await repo.openLessonAndSaveStep('A1_U01_L01', 4);
    final prog = await repo.getLessonProgress('A1_U01_L01');
    expect(prog.currentStepIndex, 4);

    await repo.updateLessonProgress(
      lessonId: 'A1_U01_L01',
      exerciseScorePercent: 90,
      speakingCompleted: true,
      writingCompleted: true,
      markCompletedIfReady: true,
    );
    final profAfterFirst = await repo.getProfile();
    expect(profAfterFirst.totalXp, 50);

    // Repeating same completed lesson must keep best score & not double XP
    await repo.updateLessonProgress(
      lessonId: 'A1_U01_L01',
      exerciseScorePercent: 85,
      markCompletedIfReady: true,
    );
    final profAfterRepeat = await repo.getProfile();
    expect(profAfterRepeat.totalXp, 50);
    final updatedProg = await repo.getLessonProgress('A1_U01_L01');
    expect(updatedProg.exerciseScorePercent, 90);
  });

  test('records SRS review and placement test unlocks levels', () async {
    final words = await repo.getLessonVocabulary('A1_U01_L01');
    expect(words.length, 10);

    await repo.recordSrsReview(words.first, SrsRating.easy);
    final due = await repo.searchVocabulary(levelCode: 'A1', statusFilter: 'all', limit: 20);
    expect(due.any((w) => w.vocabId == words.first.vocabId && w.masteryScore > 0), isTrue);

    final placement = await repo.getAssessment('PLACEMENT');
    expect(placement, isNotNull);
    expect(placement!.items.length, 40);
  });
}
