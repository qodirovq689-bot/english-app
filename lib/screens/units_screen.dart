import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/lesson_model.dart';
import '../models/level_model.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'lesson_player_screen.dart';
import 'quiz_runner_screen.dart';

class UnitsScreen extends ConsumerStatefulWidget {
  final CefrLevel level;
  const UnitsScreen({super.key, required this.level});

  @override
  ConsumerState<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends ConsumerState<UnitsScreen> {
  late Future<List<UnitModel>> _unitsFuture;

  @override
  void initState() {
    super.initState();
    _unitsFuture =
        ref.read(repositoryProvider).getUnitsByLevel(widget.level.levelCode);
  }

  void _reload() {
    setState(() {
      _unitsFuture =
          ref.read(repositoryProvider).getUnitsByLevel(widget.level.levelCode);
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.cefrColor(widget.level.levelCode);
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.level.levelCode} — ${widget.level.nameUz}'),
      ),
      body: FutureBuilder<List<UnitModel>>(
        future: _unitsFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Xatolik: ${snap.error}'));
          }
          final units = snap.data ?? [];
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: units.length,
            itemBuilder: (context, idx) {
              final unit = units[idx];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.15),
                    child: Text(
                      '${unit.unitNumber}',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    unit.titleUz,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${unit.titleEn} • ${unit.grammarFocus}'),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: unit.progressRatio,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${unit.completedLessons} / ${unit.plannedLessons} dars tugallandi',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  children: [
                    _UnitLessonsList(
                      unit: unit,
                      onChanged: () {
                        _reload();
                        ref.invalidate(levelsProvider);
                        ref.invalidate(dashboardSummaryProvider);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _UnitLessonsList extends ConsumerWidget {
  final UnitModel unit;
  final VoidCallback onChanged;

  const _UnitLessonsList({required this.unit, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<LessonSummaryInfo>>(
      future: ref.read(repositoryProvider).getLessonsByUnit(unit.unitId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          );
        }
        final lessons = snap.data!;
        return Column(
          children: [
            for (int i = 0; i < lessons.length; i++)
              Builder(builder: (context) {
                final l = lessons[i];
                final prevDone = i == 0 || lessons[i - 1].isCompleted;
                final unlocked = prevDone || l.status != 'not_started';
                return ListTile(
                  leading: Icon(
                    l.isCompleted
                        ? Icons.check_circle_rounded
                        : (unlocked
                            ? Icons.play_circle_outline_rounded
                            : Icons.lock_outline_rounded),
                    color: l.isCompleted
                        ? AppTheme.successGreen
                        : (unlocked ? AppTheme.primaryBlue : Colors.grey),
                  ),
                  title: Text('${l.lessonNumber}-dars. ${l.titleUz}'),
                  subtitle: Text(
                      '${l.titleEn} • ${l.durationMinutes} daqiqa${l.exerciseScorePercent > 0 ? " • Mashq: ${l.exerciseScorePercent.round()}%" : ""}'),
                  onTap: () async {
                    if (!unlocked) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Avval oldingi darsni yakunlang (yoki ketma-ket o\'rganing).'),
                        ),
                      );
                      return;
                    }
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            LessonPlayerScreen(lessonId: l.lessonId),
                      ),
                    );
                    onChanged();
                  },
                );
              }),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final quiz = await ref
                        .read(repositoryProvider)
                        .getAssessment('${unit.unitId}_QUIZ');
                    if (quiz != null && context.mounted) {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => QuizRunnerScreen(assessment: quiz),
                        ),
                      );
                      onChanged();
                    }
                  },
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text('${unit.unitNumber}-bo\'lim yakuniy testi'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
