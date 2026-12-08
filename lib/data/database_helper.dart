import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static const String assetDbPath = 'database/english_learning.db';
  static const String dbFileName = 'english_learning.db';

  Database? _db;
  final String? overridePath;

  DatabaseHelper({this.overridePath});

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final String path;
    if (overridePath != null) {
      path = overridePath!;
    } else {
      final dbDir = await getDatabasesPath();
      path = p.join(dbDir, dbFileName);
      final file = File(path);
      if (!await file.exists()) {
        await file.parent.create(recursive: true);
        final byteData = await rootBundle.load(assetDbPath);
        final bytes = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
        await file.writeAsBytes(bytes, flush: true);
      }
    }

    return openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onOpen: (db) async {
        await ensureRuntimeTables(db);
      },
    );
  }

  static Future<void> ensureRuntimeTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS writing_submissions (
        lesson_id TEXT PRIMARY KEY REFERENCES lessons(lesson_id),
        draft_text TEXT NOT NULL DEFAULT '',
        submitted_utc TEXT
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_activity (
        activity_date TEXT PRIMARY KEY,
        minutes_studied INTEGER NOT NULL DEFAULT 0,
        words_learned INTEGER NOT NULL DEFAULT 0,
        lessons_completed INTEGER NOT NULL DEFAULT 0,
        xp_earned INTEGER NOT NULL DEFAULT 0
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_tutor_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        lesson_id TEXT,
        roleplay_id TEXT,
        sender TEXT NOT NULL,
        message_text TEXT NOT NULL,
        correction_json TEXT,
        created_utc TEXT NOT NULL
      );
    ''');
    await db.execute('''
      INSERT OR IGNORE INTO user_profile(id, first_name, current_level, daily_goal_minutes)
      VALUES (1, 'O''quvchi', 'A1', 15);
    ''');
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
