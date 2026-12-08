enum SrsRating {
  easy,   // Oson esladim
  hard,   // Biroz qiynaldim
  forgot, // Eslay olmadim
}

class SrsCalculationResult {
  final int nextStep;
  final int nextMasteryScore;
  final DateTime nextReviewUtc;
  final Duration interval;

  const SrsCalculationResult({
    required this.nextStep,
    required this.nextMasteryScore,
    required this.nextReviewUtc,
    required this.interval,
  });
}

class SrsService {
  /// Matches tutor_config.json spaced_repetition schedule:
  /// step 0: immediately, step 1: 1d, step 2: 3d, step 3: 7d, step 4: 14d, step 5: 30d.
  static const List<int> stepDays = [0, 1, 3, 7, 14, 30];

  static SrsCalculationResult calculateNext({
    required int currentStep,
    required int currentMastery,
    required SrsRating rating,
    DateTime? nowUtc,
  }) {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    int nextStep;
    int nextMastery;
    Duration interval;

    switch (rating) {
      case SrsRating.easy:
        nextStep = (currentStep + 1).clamp(1, stepDays.length - 1);
        nextMastery = (currentMastery + 25).clamp(0, 100);
        interval = Duration(days: stepDays[nextStep]);
        break;
      case SrsRating.hard:
        nextStep = currentStep.clamp(1, stepDays.length - 1);
        nextMastery = (currentMastery + 10).clamp(0, 100);
        interval = const Duration(days: 1);
        break;
      case SrsRating.forgot:
        nextStep = 0;
        nextMastery = (currentMastery - 20).clamp(0, 100);
        interval = const Duration(minutes: 10);
        break;
    }

    return SrsCalculationResult(
      nextStep: nextStep,
      nextMasteryScore: nextMastery,
      nextReviewUtc: now.add(interval),
      interval: interval,
    );
  }

  static String formatIntervalUz(Duration interval) {
    if (interval.inDays >= 1) {
      return '${interval.inDays} kundan keyin';
    }
    if (interval.inHours >= 1) {
      return '${interval.inHours} soatdan keyin';
    }
    return '${interval.inMinutes} daqiqadan keyin';
  }
}
