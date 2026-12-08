import 'dart:convert';

class UserProfile {
  final String firstName;
  final String currentLevel;
  final int dailyGoalMinutes;
  final int streakDays;
  final int totalXp;
  final String themeMode; // 'system', 'light', 'dark'
  final double playbackSpeed;
  final List<String> unlockedLevels;
  final String? lastLessonId;
  final String? updatedUtc;

  const UserProfile({
    this.firstName = "O'quvchi",
    this.currentLevel = 'A1',
    this.dailyGoalMinutes = 15,
    this.streakDays = 0,
    this.totalXp = 0,
    this.themeMode = 'system',
    this.playbackSpeed = 1.0,
    this.unlockedLevels = const ['A1'],
    this.lastLessonId,
    this.updatedUtc,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    List<String> unlocked = ['A1'];
    try {
      final raw = map['unlocked_levels_json'] as String?;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          unlocked = decoded.map((e) => e.toString()).toList();
        }
      }
    } catch (_) {}

    return UserProfile(
      firstName: map['first_name'] as String? ?? "O'quvchi",
      currentLevel: map['current_level'] as String? ?? 'A1',
      dailyGoalMinutes: (map['daily_goal_minutes'] as num?)?.toInt() ?? 15,
      streakDays: (map['streak_days'] as num?)?.toInt() ?? 0,
      totalXp: (map['total_xp'] as num?)?.toInt() ?? 0,
      themeMode: map['theme_mode'] as String? ?? 'system',
      playbackSpeed: (map['playback_speed'] as num?)?.toDouble() ?? 1.0,
      unlockedLevels: unlocked,
      lastLessonId: map['last_lesson_id'] as String?,
      updatedUtc: map['updated_utc'] as String?,
    );
  }
}

class DailyActivity {
  final String activityDate; // YYYY-MM-DD
  final int minutesStudied;
  final int wordsLearned;
  final int lessonsCompleted;
  final int xpEarned;

  const DailyActivity({
    required this.activityDate,
    this.minutesStudied = 0,
    this.wordsLearned = 0,
    this.lessonsCompleted = 0,
    this.xpEarned = 0,
  });

  factory DailyActivity.fromMap(Map<String, dynamic> map) {
    return DailyActivity(
      activityDate: map['activity_date'] as String? ?? '',
      minutesStudied: (map['minutes_studied'] as num?)?.toInt() ?? 0,
      wordsLearned: (map['words_learned'] as num?)?.toInt() ?? 0,
      lessonsCompleted: (map['lessons_completed'] as num?)?.toInt() ?? 0,
      xpEarned: (map['xp_earned'] as num?)?.toInt() ?? 0,
    );
  }
}
