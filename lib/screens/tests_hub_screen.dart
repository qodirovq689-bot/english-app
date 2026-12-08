import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/assessment_model.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'quiz_runner_screen.dart';

class TestsHubScreen extends ConsumerStatefulWidget {
  const TestsHubScreen({super.key});

  @override
  ConsumerState<TestsHubScreen> createState() => _TestsHubScreenState();
}

class _TestsHubScreenState extends ConsumerState<TestsHubScreen> {
  String _selectedLevel = 'A1';
  List<AssessmentAttempt> _history = [];
  List<AssessmentModel> _unitQuizzes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final repo = ref.read(repositoryProvider);
    final profile = await repo.getProfile();
    final history = await repo.getAssessmentAttempts(limit: 20);
    final units = await repo.getAssessments(type: 'unit_quiz');
    if (!mounted) return;
    setState(() {
      _selectedLevel = profile.currentLevel;
      _history = history;
      _unitQuizzes = units;
      _loading = false;
    });
  }

  Future<void> _runById(String assessmentId) async {
    final assessment =
        await ref.read(repositoryProvider).getAssessment(assessmentId);
    if (assessment == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => QuizRunnerScreen(assessment: assessment)),
    );
    _loadData();
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(levelsProvider);
  }

  Future<void> _runFocused(String kind) async {
    final assessment = await ref
        .read(repositoryProvider)
        .buildFocusedAssessment(kind: kind, levelCode: _selectedLevel);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => QuizRunnerScreen(assessment: assessment)),
    );
    _loadData();
    ref.invalidate(dashboardSummaryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final levelUnitQuizzes =
        _unitQuizzes.where((u) => u.levelCode == _selectedLevel).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Testlar va Baholash')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                  child: ListTile(
                    leading: const Icon(Icons.assignment_turned_in_rounded,
                        color: AppTheme.primaryBlue, size: 32),
                    title: const Text('Placement Test (Darajani aniqlash)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                        'A1–C1 oralig\'idagi taxminiy bilimingizni aniqlaydi (40 savol).'),
                    trailing: FilledButton(
                      onPressed: () => _runById('PLACEMENT'),
                      child: const Text('Boshlash'),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Daraja tanlang:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['A1', 'A2', 'B1', 'B2', 'C1']
                      .map((lv) => ChoiceChip(
                            label: Text(lv),
                            selected: _selectedLevel == lv,
                            onSelected: (_) =>
                                setState(() => _selectedLevel = lv),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 14),
                const Text('Maxsus test turlari:',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TestTypeChip(
                      icon: Icons.emoji_events_outlined,
                      label: '$_selectedLevel Yakuniy test',
                      onTap: () => _runById('${_selectedLevel}_FINAL'),
                    ),
                    _TestTypeChip(
                      icon: Icons.translate_rounded,
                      label: 'Lug\'at testi',
                      onTap: () => _runFocused('vocabulary'),
                    ),
                    _TestTypeChip(
                      icon: Icons.rule_rounded,
                      label: 'Grammatika testi',
                      onTap: () => _runFocused('grammar'),
                    ),
                    _TestTypeChip(
                      icon: Icons.headphones_rounded,
                      label: 'Listening testi',
                      onTap: () => _runFocused('listening'),
                    ),
                    _TestTypeChip(
                      icon: Icons.menu_book_rounded,
                      label: 'Reading testi',
                      onTap: () => _runFocused('reading'),
                    ),
                    _TestTypeChip(
                      icon: Icons.psychology_outlined,
                      label: 'Umumiy bilim testi',
                      onTap: () => _runFocused('general'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ExpansionTile(
                  title: Text(
                      '$_selectedLevel bo\'lim testlari (${levelUnitQuizzes.length} ta)'),
                  children: levelUnitQuizzes
                      .map((q) => ListTile(
                            title: Text(q.titleUz),
                            subtitle: Text(
                                '${q.items.length} savol • ${q.durationMinutes} daqiqa'),
                            trailing: const Icon(Icons.play_arrow_rounded),
                            onTap: () => _runById(q.assessmentId),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 16),
                const Text('So\'nggi test natijalari:',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (_history.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Hali test topshirilmagan.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  )
                else
                  ..._history.map((h) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            h.passed
                                ? Icons.check_circle_rounded
                                : Icons.cancel_outlined,
                            color: h.passed
                                ? AppTheme.successGreen
                                : AppTheme.errorRed,
                          ),
                          title: Text(
                              '${h.assessmentId} — ${h.percent.round()}% (${h.scorePoints}/${h.maxPoints})'),
                          subtitle: Text(
                            h.estimatedLevel != null
                                ? 'Taxminiy daraja: ${h.estimatedLevel} • ${h.attemptedAtUtc.split("T").first}'
                                : h.attemptedAtUtc.split('T').first,
                          ),
                          trailing: h.answers.isNotEmpty
                              ? TextButton(
                                  onPressed: () =>
                                      _showAttemptDetails(context, h),
                                  child: const Text('Tahlil'),
                                )
                              : null,
                        ),
                      )),
                const SizedBox(height: 12),
                Text(
                  'Eslatma: Barcha CEFR test natijalari ilova ichidagi taxminiy o\'quv ko\'rsatkichidir; rasmiy xalqaro CEFR sertifikati o\'rnini bosmaydi.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }

  void _showAttemptDetails(BuildContext context, AssessmentAttempt attempt) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (_, ctrl) => ListView.builder(
          controller: ctrl,
          padding: const EdgeInsets.all(16),
          itemCount: attempt.answers.length,
          itemBuilder: (_, idx) {
            final a = attempt.answers[idx];
            final ok = a['correct'] == true;
            return Card(
              child: ListTile(
                leading: Icon(
                  ok ? Icons.check_circle : Icons.close,
                  color: ok ? AppTheme.successGreen : AppTheme.errorRed,
                ),
                title: Text(a['prompt']?.toString() ?? ''),
                subtitle: Text(
                  'Sizning javobingiz: ${a['userAnswer']}\nTo\'g\'ri javob: ${a['expectedAnswer']}'
                  '${(a['explanation'] ?? '').toString().isNotEmpty ? '\nIzoh: ${a['explanation']}' : ''}',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TestTypeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TestTypeChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: onTap,
    );
  }
}
