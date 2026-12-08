import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/learning_repository.dart';
import '../models/lesson_model.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'grammar_screen.dart';
import 'lesson_player_screen.dart';
import 'profile_screen.dart';
import 'quiz_runner_screen.dart';
import 'srs_review_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(dashboardSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ingliz Tili A1–C1'),
        actions: [
          IconButton(
            tooltip: 'Grammatika',
            icon: const Icon(Icons.menu_book_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const GrammarScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Profil va sozlamalar',
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
              ref.invalidate(dashboardSummaryProvider);
            },
          ),
        ],
      ),
      body: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Ma\'lumotlarni yuklashda xatolik: $err'),
          ),
        ),
        data: (dash) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(dashboardSummaryProvider),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _WelcomeCard(dash: dash),
              const SizedBox(height: 16),
              _QuickStatsGrid(dash: dash),
              const SizedBox(height: 16),
              if (dash.lastLesson != null) ...[
                _LessonActionCard(
                  title: 'Oxirgi davom ettirilgan dars',
                  lesson: dash.lastLesson!,
                  buttonLabel: 'Davom ettirish',
                  icon: Icons.play_circle_fill_rounded,
                  onOpen: () => _openLesson(context, ref, dash.lastLesson!),
                ),
                const SizedBox(height: 12),
              ],
              if (dash.recommendedLesson != null) ...[
                _LessonActionCard(
                  title: 'Keyingi tavsiya etilgan dars',
                  lesson: dash.recommendedLesson!,
                  buttonLabel: 'Darsni boshlash',
                  icon: Icons.auto_awesome_rounded,
                  onOpen: () =>
                      _openLesson(context, ref, dash.recommendedLesson!),
                ),
                const SizedBox(height: 12),
              ],
              _SrsDueBanner(
                dueCount: dash.dueReviewCount,
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SrsReviewScreen()),
                  );
                  ref.invalidate(dashboardSummaryProvider);
                },
              ),
              const SizedBox(height: 16),
              _QuickModulesRow(
                onPlacement: () async {
                  final assessment = await ref
                      .read(repositoryProvider)
                      .getAssessment('PLACEMENT');
                  if (assessment != null && context.mounted) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => QuizRunnerScreen(assessment: assessment),
                      ),
                    );
                    ref.invalidate(dashboardSummaryProvider);
                    ref.invalidate(levelsProvider);
                  }
                },
                onGrammar: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const GrammarScreen()),
                ),
              ),
              const SizedBox(height: 16),
              _WeeklyActivityChart(dash: dash),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openLesson(
    BuildContext context,
    WidgetRef ref,
    LessonSummaryInfo lesson,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(lessonId: lesson.lessonId),
      ),
    );
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(levelsProvider);
  }
}

class _WelcomeCard extends StatelessWidget {
  final DashboardSummary dash;
  const _WelcomeCard({required this.dash});

  @override
  Widget build(BuildContext context) {
    final profile = dash.profile;
    final ratio = dash.totalLessons == 0
        ? 0.0
        : (dash.completedLessons / dash.totalLessons).clamp(0.0, 1.0);
    final goalRatio = profile.dailyGoalMinutes == 0
        ? 0.0
        : (dash.todayMinutesStudied / profile.dailyGoalMinutes).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.cefrColor(profile.currentLevel),
            AppTheme.primaryBlue,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Salom, ${profile.firstName}!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Joriy CEFR darajangiz: ${profile.currentLevel}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department_rounded,
                        color: Colors.amberAccent, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      '${profile.streakDays} kun',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Umumiy progress: ${dash.completedLessons} / ${dash.totalLessons} dars',
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              Text(
                '${(ratio * 100).toStringAsFixed(1)}%',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Kunlik maqsad: ${dash.todayMinutesStudied} / ${profile.dailyGoalMinutes} daqiqa',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                '${(goalRatio * 100).round()}%',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: goalRatio,
              minHeight: 6,
              backgroundColor: Colors.white24,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Colors.amberAccent),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatsGrid extends StatelessWidget {
  final DashboardSummary dash;
  const _QuickStatsGrid({required this.dash});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Bugun so\'zlar',
            value: '${dash.todayWordsLearned}',
            icon: Icons.translate_rounded,
            color: AppTheme.secondaryTeal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            label: 'O\'rtacha test',
            value: '${dash.averageTestScore.round()}%',
            icon: Icons.analytics_outlined,
            color: AppTheme.primaryBlue,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            label: 'Jami XP',
            value: '${dash.profile.totalXp}',
            icon: Icons.bolt_rounded,
            color: AppTheme.warmAmber,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonActionCard extends StatelessWidget {
  final String title;
  final LessonSummaryInfo lesson;
  final String buttonLabel;
  final IconData icon;
  final VoidCallback onOpen;

  const _LessonActionCard({
    required this.title,
    required this.lesson,
    required this.buttonLabel,
    required this.icon,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor:
                  AppTheme.cefrColor(lesson.levelCode).withValues(alpha: 0.15),
              child: Icon(icon, color: AppTheme.cefrColor(lesson.levelCode)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${lesson.lessonId}: ${lesson.titleUz}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    lesson.titleEn,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onOpen,
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _SrsDueBanner extends StatelessWidget {
  final int dueCount;
  final VoidCallback onTap;
  const _SrsDueBanner({required this.dueCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppTheme.warmAmber.withValues(alpha: 0.1),
      child: ListTile(
        leading: const Icon(Icons.replay_circle_filled_rounded,
            color: AppTheme.warmAmber, size: 32),
        title: Text(
          dueCount > 0
              ? 'Takrorlash vaqti kelgan so\'zlar: $dueCount ta'
              : 'Interval takrorlash (SRS) mashqi',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          'O\'rganilgan so\'zlarni xotirada mustahkamlang',
        ),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: onTap,
      ),
    );
  }
}

class _QuickModulesRow extends StatelessWidget {
  final VoidCallback onPlacement;
  final VoidCallback onGrammar;

  const _QuickModulesRow({
    required this.onPlacement,
    required this.onGrammar,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPlacement,
            icon: const Icon(Icons.quiz_outlined),
            label: const Text('Darajani aniqlash'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onGrammar,
            icon: const Icon(Icons.rule_rounded),
            label: const Text('Grammatika (864)'),
          ),
        ),
      ],
    );
  }
}

class _WeeklyActivityChart extends StatelessWidget {
  final DashboardSummary dash;
  const _WeeklyActivityChart({required this.dash});

  @override
  Widget build(BuildContext context) {
    final days = dash.recentActivity;
    final maxMin = days.fold<int>(
        15, (m, d) => d.minutesStudied > m ? d.minutesStudied : m);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'So\'nggi kunlar faolligi',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 12),
            if (days.isEmpty)
              Text(
                'Hali o\'quv faolligi yozilmagan. Birinchi darsni boshlang!',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              SizedBox(
                height: 110,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: days.map((d) {
                    final h = ((d.minutesStudied / maxMin) * 72).clamp(6.0, 72.0);
                    final label = d.activityDate.length >= 10
                        ? d.activityDate.substring(5)
                        : d.activityDate;
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${d.minutesStudied}m',
                              style: const TextStyle(fontSize: 10)),
                          const SizedBox(height: 4),
                          Container(
                            width: 18,
                            height: h,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryBlue,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(label, style: const TextStyle(fontSize: 10)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
