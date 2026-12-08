class VocabularyItem {
  final String vocabId;
  final String lessonId;
  final String levelCode;
  final String en;
  final String ipa;
  final String pronunciationUz;
  final String uz;
  final String partOfSpeech;
  final String topic;
  final String exampleEn;
  final String exampleUz;
  final String collocations;
  final int difficulty;
  final int srsStep;
  final int masteryScore;
  final String? nextReviewUtc;
  final String? lastReviewedUtc;

  const VocabularyItem({
    required this.vocabId,
    required this.lessonId,
    required this.levelCode,
    required this.en,
    required this.ipa,
    required this.pronunciationUz,
    required this.uz,
    required this.partOfSpeech,
    required this.topic,
    required this.exampleEn,
    required this.exampleUz,
    required this.collocations,
    required this.difficulty,
    this.srsStep = 0,
    this.masteryScore = 0,
    this.nextReviewUtc,
    this.lastReviewedUtc,
  });

  bool get isMastered => masteryScore >= 80;
  bool get isLearned => lastReviewedUtc != null;

  bool isDueNow(DateTime nowUtc) {
    if (nextReviewUtc == null) return false;
    final dt = DateTime.tryParse(nextReviewUtc!);
    if (dt == null) return false;
    return !dt.isAfter(nowUtc);
  }

  factory VocabularyItem.fromMap(Map<String, dynamic> map) {
    return VocabularyItem(
      vocabId: map['vocab_id'] as String? ?? '',
      lessonId: map['lesson_id'] as String? ?? '',
      levelCode: map['level_code'] as String? ?? 'A1',
      en: map['en'] as String? ?? '',
      ipa: map['ipa'] as String? ?? '',
      pronunciationUz: map['pronunciation_uz'] as String? ?? '',
      uz: map['uz'] as String? ?? '',
      partOfSpeech: map['part_of_speech'] as String? ?? '',
      topic: map['topic'] as String? ?? '',
      exampleEn: map['example_en'] as String? ?? '',
      exampleUz: map['example_uz'] as String? ?? '',
      collocations: map['collocations'] as String? ?? '',
      difficulty: (map['difficulty'] as num?)?.toInt() ?? 1,
      srsStep: (map['srs_step'] as num?)?.toInt() ?? 0,
      masteryScore: (map['mastery_score'] as num?)?.toInt() ?? 0,
      nextReviewUtc: map['next_review_utc'] as String?,
      lastReviewedUtc: map['last_reviewed_utc'] as String?,
    );
  }
}
