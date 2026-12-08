class CefrLevel {
  final String levelCode;
  final int sortOrder;
  final String nameEn;
  final String nameUz;
  final int plannedUnits;
  final int plannedLessons;
  final int completedLessons;

  const CefrLevel({
    required this.levelCode,
    required this.sortOrder,
    required this.nameEn,
    required this.nameUz,
    required this.plannedUnits,
    required this.plannedLessons,
    this.completedLessons = 0,
  });

  double get progressRatio =>
      plannedLessons == 0 ? 0 : (completedLessons / plannedLessons).clamp(0.0, 1.0);

  factory CefrLevel.fromMap(Map<String, dynamic> map, {int completed = 0}) {
    return CefrLevel(
      levelCode: map['level_code'] as String? ?? 'A1',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 1,
      nameEn: map['name_en'] as String? ?? '',
      nameUz: map['name_uz'] as String? ?? '',
      plannedUnits: (map['planned_units'] as num?)?.toInt() ?? 0,
      plannedLessons: (map['planned_lessons'] as num?)?.toInt() ?? 0,
      completedLessons: completed,
    );
  }
}

class UnitModel {
  final String unitId;
  final String levelCode;
  final int unitNumber;
  final String titleEn;
  final String titleUz;
  final String grammarFocus;
  final int plannedLessons;
  final int completedLessons;

  const UnitModel({
    required this.unitId,
    required this.levelCode,
    required this.unitNumber,
    required this.titleEn,
    required this.titleUz,
    required this.grammarFocus,
    required this.plannedLessons,
    this.completedLessons = 0,
  });

  double get progressRatio =>
      plannedLessons == 0 ? 0 : (completedLessons / plannedLessons).clamp(0.0, 1.0);

  factory UnitModel.fromMap(Map<String, dynamic> map, {int completed = 0}) {
    return UnitModel(
      unitId: map['unit_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      unitNumber: (map['unit_number'] as num?)?.toInt() ?? 1,
      titleEn: map['title_en'] as String? ?? '',
      titleUz: map['title_uz'] as String? ?? '',
      grammarFocus: map['grammar_focus'] as String? ?? '',
      plannedLessons: (map['planned_lessons'] as num?)?.toInt() ?? 8,
      completedLessons: completed,
    );
  }
}
