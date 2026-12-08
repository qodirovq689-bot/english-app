import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'quiz_runner_screen.dart';
import 'units_screen.dart';

class LevelsScreen extends ConsumerWidget {
  const LevelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levelsAsync = ref.watch(levelsProvider);
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('CEFR Darajalari (A1–C1)'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final assessment = await ref
                  .read(repositoryProvider)
                  .getAssessment('PLACEMENT');
              if (assessment != null && context.mounted) {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => QuizRunnerScreen(assessment: assessment),
                  ),
                );
                ref.invalidate(levelsProvider);
                ref.invalidate(userProfileProvider);
                ref.invalidate(dashboardSummaryProvider);
              }
            },
            icon: const Icon(Icons.assignment_turned_in_outlined),
            label: const Text('Placement Test'),
          ),
        ],
      ),
      body: levelsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Xatolik: $err')),
        data: (levels) {
          final unlocked =
              profileAsync.valueOrNull?.unlockedLevels ?? const ['A1'];

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: levels.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final lv = levels[index];
              final isUnlocked = unlocked.contains(lv.levelCode);
              final color = AppTheme.cefrColor(lv.levelCode);

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              lv.levelCode,
                              style: TextStyle(
                                color: color,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${lv.nameUz} (${lv.nameEn})',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${lv.plannedUnits} ta unit • ${lv.completedLessons}/${lv.plannedLessons} dars',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isUnlocked
                                ? Icons.lock_open_rounded
                                : Icons.lock_outline_rounded,
                            color: isUnlocked ? color : Colors.grey,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: lv.progressRatio,
                          minHeight: 8,
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.15),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                if (!isUnlocked) {
                                  _showUnlockDialog(context, ref, lv.levelCode);
                                  return;
                                }
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => UnitsScreen(level: lv),
                                  ),
                                );
                              },
                              style: FilledButton.styleFrom(
                                  backgroundColor:
                                      isUnlocked ? color : Colors.grey),
                              child: Text(isUnlocked
                                  ? 'Unitlarni ochish'
                                  : 'Darajani ochish'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () async {
                              final finalTest = await ref
                                  .read(repositoryProvider)
                                  .getAssessment('${lv.levelCode}_FINAL');
                              if (finalTest != null && context.mounted) {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        QuizRunnerScreen(assessment: finalTest),
                                  ),
                                );
                                ref.invalidate(levelsProvider);
                                ref.invalidate(userProfileProvider);
                              }
                            },
                            child: const Text('Yakuniy test'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showUnlockDialog(
      BuildContext context, WidgetRef ref, String levelCode) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$levelCode darajasi qulflangan'),
        content: const Text(
          'Keyingi darajani ochish uchun oldingi daraja yakuniy testidan o\'ting yoki Placement test topshiring. Xohlasangiz hozir shu darajani o\'zingiz ham ochishingiz mumkin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () async {
              final repo = ref.read(repositoryProvider);
              final prof = await repo.getProfile();
              final updated = {...prof.unlockedLevels, levelCode}.toList();
              await repo.updateProfile(
                  unlockedLevels: updated, currentLevel: levelCode);
              ref.invalidate(userProfileProvider);
              ref.invalidate(levelsProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Baribir ochish'),
          ),
        ],
      ),
    );
  }
}
