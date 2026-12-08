import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/assessment_model.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class QuizRunnerScreen extends ConsumerStatefulWidget {
  final AssessmentModel assessment;
  const QuizRunnerScreen({super.key, required this.assessment});

  @override
  ConsumerState<QuizRunnerScreen> createState() => _QuizRunnerScreenState();
}

class _QuizRunnerScreenState extends ConsumerState<QuizRunnerScreen> {
  final Map<int, int> _mc = {};
  final Map<int, TextEditingController> _fill = {};
  final Map<int, List<String>> _sb = {};
  Timer? _timer;
  late int _secondsLeft;
  bool _submitted = false;
  int _earnedPoints = 0;
  int _totalPoints = 0;
  double _percent = 0;
  String? _estimatedLevel;
  List<Map<String, dynamic>> _reviewRows = [];

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.assessment.durationMinutes * 60;
    for (int i = 0; i < widget.assessment.items.length; i++) {
      final item = widget.assessment.items[i];
      if (item.type == 'fill_in_blank') {
        _fill[i] = TextEditingController();
      } else if (item.type == 'sentence_building') {
        _sb[i] = [];
      }
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _submitted) return;
      if (_secondsLeft <= 1) {
        _submit();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _fill.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _norm(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.?!,]+$'), '');

  String _estimateCefrFromPlacement(List<AssessmentItem> items, List<bool> results) {
    final scoreByLevel = <String, int>{'A1': 0, 'A2': 0, 'B1': 0, 'B2': 0, 'C1': 0};
    final totalByLevel = <String, int>{'A1': 0, 'A2': 0, 'B1': 0, 'B2': 0, 'C1': 0};
    for (int i = 0; i < items.length; i++) {
      final tag = items[i].levelTag;
      if (tag != null && totalByLevel.containsKey(tag)) {
        totalByLevel[tag] = totalByLevel[tag]! + 1;
        if (results[i]) {
          scoreByLevel[tag] = scoreByLevel[tag]! + 1;
        }
      }
    }
    String estimated = 'A1';
    for (final lv in ['A1', 'A2', 'B1', 'B2', 'C1']) {
      final tot = totalByLevel[lv] ?? 0;
      final got = scoreByLevel[lv] ?? 0;
      if (tot > 0 && (got / tot) >= 0.6) {
        estimated = lv;
      } else {
        break;
      }
    }
    return estimated;
  }

  Future<void> _submit() async {
    if (_submitted) return;
    _timer?.cancel();

    final items = widget.assessment.items;
    int earned = 0;
    int total = 0;
    final bools = <bool>[];
    final review = <Map<String, dynamic>>[];

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      total += item.points;
      String userAns = '';
      bool ok = false;

      if (item.type == 'multiple_choice') {
        final idx = _mc[i];
        userAns = (idx != null && idx >= 0 && idx < item.options.length)
            ? item.options[idx]
            : '(tanlanmadi)';
        ok = idx == item.correctIndex;
      } else if (item.type == 'sentence_building') {
        userAns = (_sb[i] ?? []).join(' ');
        ok = _norm(userAns) == _norm(item.expectedAnswer);
      } else {
        userAns = _fill[i]?.text ?? '';
        ok = _norm(userAns) == _norm(item.expectedAnswer);
      }

      if (ok) earned += item.points;
      bools.add(ok);
      review.add({
        'id': item.id,
        'prompt': item.prompt,
        'userAnswer': userAns,
        'expectedAnswer': item.expectedAnswer,
        'correct': ok,
        'explanation': item.explanationUz,
      });
    }

    final pct = total == 0 ? 100.0 : (earned / total) * 100.0;
    final passThreshold = widget.assessment.passPercent ?? 70;
    final passed = pct >= passThreshold;
    final est = widget.assessment.assessmentType == 'placement_test'
        ? _estimateCefrFromPlacement(items, bools)
        : null;

    await ref.read(repositoryProvider).saveAssessmentAttempt(
          assessment: widget.assessment,
          scorePoints: earned,
          maxPoints: total,
          percent: pct,
          passed: passed,
          answers: review,
          estimatedLevel: est,
        );

    if (!mounted) return;
    setState(() {
      _submitted = true;
      _earnedPoints = earned;
      _totalPoints = total;
      _percent = pct;
      _estimatedLevel = est;
      _reviewRows = review;
    });
  }

  String _fmtTimer() {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.assessment.items;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.assessment.titleUz),
        actions: [
          if (!_submitted)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Chip(
                  avatar: const Icon(Icons.timer_outlined, size: 16),
                  label: Text(_fmtTimer()),
                ),
              ),
            ),
        ],
      ),
      body: _submitted
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          'Natija: ${_percent.round()}%',
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text('Ball: $_earnedPoints / $_totalPoints'),
                        if (_estimatedLevel != null) ...[
                          const SizedBox(height: 8),
                          Chip(
                            label: Text(
                              'Taxminiy CEFR darajangiz: $_estimatedLevel',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          'Bu natija faqat ilova ichidagi taxminiy o\'quv ko\'rsatkichidir (rasmiy CEFR sertifikati emas).',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Tayyor'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Savollar tahlili:',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ..._reviewRows.map((r) {
                  final ok = r['correct'] == true;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        ok ? Icons.check_circle : Icons.cancel,
                        color: ok ? AppTheme.successGreen : AppTheme.errorRed,
                      ),
                      title: Text(r['prompt']?.toString() ?? ''),
                      subtitle: Text(
                        'Sizning javobingiz: ${r['userAnswer']}\nTo\'g\'ri javob: ${r['expectedAnswer']}'
                        '${(r['explanation'] ?? '').toString().isNotEmpty ? '\n${r['explanation']}' : ''}',
                      ),
                    ),
                  );
                }),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length + 1,
              itemBuilder: (context, idx) {
                if (idx == items.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: FilledButton.icon(
                      onPressed: _submit,
                      icon: const Icon(Icons.done_all_rounded),
                      label: const Text('Testni yakunlash'),
                    ),
                  );
                }

                final item = items[idx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Savol ${idx + 1}/${items.length}',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const Spacer(),
                            if (item.levelTag != null)
                              Chip(
                                label: Text(item.levelTag!),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(item.prompt,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 8),
                        if (item.type == 'multiple_choice')
                          for (int oi = 0; oi < item.options.length; oi++)
                            RadioListTile<int>(
                              dense: true,
                              value: oi,
                              groupValue: _mc[idx],
                              title: Text(item.options[oi]),
                              onChanged: (v) => setState(() => _mc[idx] = v!),
                            ),
                        if (item.type == 'fill_in_blank')
                          TextField(
                            controller: _fill[idx],
                            decoration: const InputDecoration(
                              hintText: 'Javobni kiriting...',
                            ),
                          ),
                        if (item.type == 'sentence_building') ...[
                          Builder(builder: (context) {
                            final chosen = _sb[idx] ?? [];
                            final remaining = List<String>.from(item.words);
                            for (final w in chosen) {
                              remaining.remove(w);
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  children: chosen
                                      .asMap()
                                      .entries
                                      .map((e) => InputChip(
                                            label: Text(e.value),
                                            onDeleted: () => setState(
                                                () => chosen.removeAt(e.key)),
                                          ))
                                      .toList(),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  children: remaining
                                      .map((w) => ActionChip(
                                            label: Text(w),
                                            onPressed: () =>
                                                setState(() => chosen.add(w)),
                                          ))
                                      .toList(),
                                ),
                              ],
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
