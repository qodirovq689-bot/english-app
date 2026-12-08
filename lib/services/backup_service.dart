import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class BackupService {
  static Future<String> exportProgressJson(Database db) async {
    final profile = await db.query('user_profile');
    final lessons = await db.query('lesson_progress');
    final writings = await db.query('writing_submissions');
    final srs = await db.query('vocabulary_srs');
    final assessments = await db.query('assessment_attempts');
    final activity = await db.query('daily_activity');

    final payload = {
      'backup_version': '1.0',
      'exported_utc': DateTime.now().toUtc().toIso8601String(),
      'user_profile': profile,
      'lesson_progress': lessons,
      'writing_submissions': writings,
      'vocabulary_srs': srs,
      'assessment_attempts': assessments,
      'daily_activity': activity,
    };

    final dir = await getApplicationDocumentsDirectory();
    final fileName =
        'english_app_backup_${DateTime.now().millisecondsSinceEpoch}.json';
    final outFile = File(p.join(dir.path, fileName));
    await outFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
    return outFile.path;
  }

  static Future<int> importProgressJson(Database db, String jsonString) async {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    int restored = 0;

    await db.transaction((txn) async {
      final profiles = decoded['user_profile'] as List? ?? [];
      for (final row in profiles.whereType<Map>()) {
        await txn.insert(
          'user_profile',
          Map<String, Object?>.from(row),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        restored++;
      }

      for (final table in [
        'lesson_progress',
        'writing_submissions',
        'vocabulary_srs',
        'daily_activity',
      ]) {
        final rows = decoded[table] as List? ?? [];
        for (final row in rows.whereType<Map>()) {
          await txn.insert(
            table,
            Map<String, Object?>.from(row),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          restored++;
        }
      }

      final attempts = decoded['assessment_attempts'] as List? ?? [];
      for (final row in attempts.whereType<Map>()) {
        final map = Map<String, Object?>.from(row)..remove('attempt_id');
        await txn.insert('assessment_attempts', map);
        restored++;
      }
    });

    return restored;
  }
}
