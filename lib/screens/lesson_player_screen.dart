import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/exercise_model.dart';
import '../models/grammar_model.dart';
import '../models/lesson_model.dart';
import '../models/roleplay_model.dart';
import '../models/vocabulary_model.dart';
import '../providers/app_providers.dart';
import '../services/srs_service.dart';
import '../theme/app_theme.dart';
import '../widgets/audio_player_bar.dart';
import 'ai_tutor_screen.dart';

class _LessonBundle {
  final LessonDetail detail;
  final LessonProgress progress;
  final List<VocabularyItem> vocab;
  final List<GrammarTopic> grammar;
  final List<ExerciseItem> exercises;
  final List<AiRoleplay> roleplays;
  final String writingDraft;

  const _LessonBundle({
    required this.detail,
    required this.progress,
    required this.vocab,
    required this.grammar,
    required this.exercises,
    required this.roleplays,
    required this.writingDraft,
  });
}

class LessonPlayerScreen extends ConsumerStatefulWidget {
  final String lessonId;
  const LessonPlayerScreen({super.key, required this.lessonId});

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  static const List<String> _stepTitles = [
    '1. Maqsad',
    '2. Lug\'at',
    '3. Dialog',
    '4. Grammatika',
    '5. Listening',
    '6. Speaking',
    '7. Reading',
    '8. Writing',
    '9. Mashqlar',
    '10. Roleplay & Yakun',
  ];

  _LessonBundle? _bundle;
  bool _loading = true;
  String? _error;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(repositoryProvider);
      final detail = await repo.getLessonDetail(widget.lessonId);
      if (detail == null) {
        setState(() {
          _error = 'Dars topilmadi: ${widget.lessonId}';
          _loading = false;
        });
        return;
      }
      final progress = await repo.getLessonProgress(widget.lessonId);
      final vocab = await repo.getLessonVocabulary(widget.lessonId);
      final grammar = await repo.getLessonGrammar(widget.lessonId);
      final exercises = await repo.getLessonExercises(widget.lessonId);
      final roleplays = await repo.getLessonRoleplays(widget.lessonId);
      final draft = await repo.getWritingDraft(widget.lessonId);

      final initialStep =
          progress.currentStepIndex.clamp(0, _stepTitles.length - 1);
      await repo.openLessonAndSaveStep(widget.lessonId, initialStep);

      if (!mounted) return;
      setState(() {
        _bundle = _LessonBundle(
          detail: detail,
          progress: progress,
          vocab: vocab,
          grammar: grammar,
          exercises: exercises,
          roleplays: roleplays,
          writingDraft: draft,
        );
        _step = initialStep;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Darsni yuklashda xatolik: $e';
        _loading = false;
      });
    }
  }

  Future<void> _goToStep(int nextStep) async {
    final clamped = nextStep.clamp(0, _stepTitles.length - 1);
    setState(() => _step = clamped);
    await ref
        .read(repositoryProvider)
        .openLessonAndSaveStep(widget.lessonId, clamped);
  }

  Future<void> _refreshProgress() async {
    if (_bundle == null) return;
    final p = await ref.read(repositoryProvider).getLessonProgress(widget.lessonId);
    if (!mounted) return;
    setState(() {
      _bundle = _LessonBundle(
        detail: _bundle!.detail,
        progress: p,
        vocab: _bundle!.vocab,
        grammar: _bundle!.grammar,
        exercises: _bundle!.exercises,
        roleplays: _bundle!.roleplays,
        writingDraft: _bundle!.writingDraft,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || _bundle == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.lessonId)),
        body: Center(child: Text(_error ?? 'Noma\'lum xatolik')),
      );
    }

    final bundle = _bundle!;
    final d = bundle.detail;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(d.titleUz, style: const TextStyle(fontSize: 16)),
            Text(
              '${d.lessonId} • ${d.titleEn}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          if (bundle.progress.status == 'completed')
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Chip(
                avatar: Icon(Icons.check_circle,
                    color: AppTheme.successGreen, size: 18),
                label: Text('Tugallangan'),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: _stepTitles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final selected = idx == _step;
                return ChoiceChip(
                  label: Text(_stepTitles[idx]),
                  selected: selected,
                  onSelected: (_) => _goToStep(idx),
                );
              },
            ),
          ),
          LinearProgressIndicator(
            value: (_step + 1) / _stepTitles.length,
            minHeight: 4,
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              child: _buildStepBody(bundle),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                border: Border(
                  top: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: Row(
                children: [
                  if (_step > 0)
                    OutlinedButton.icon(
                      onPressed: () => _goToStep(_step - 1),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Oldingi'),
                    ),
                  const Spacer(),
                  if (_step < _stepTitles.length - 1)
                    FilledButton.icon(
                      onPressed: () => _goToStep(_step + 1),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Keyingi bosqich'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: () => _finishLesson(bundle),
                      icon: const Icon(Icons.done_all_rounded),
                      label: const Text('Darsni yakunlash'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _finishLesson(_LessonBundle bundle) async {
    final repo = ref.read(repositoryProvider);
    final updated = await repo.updateLessonProgress(
      lessonId: bundle.detail.lessonId,
      markCompletedIfReady: true,
    );
    await _refreshProgress();
    if (!mounted) return;
    if (updated.status == 'completed') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tabriklaymiz! Dars muvaffaqiyatli yakunlandi (+50 XP).'),
        ),
      );
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Darsni yakunlash uchun: Mashqlar >=80% (hozir ${updated.exerciseScorePercent.round()}%), Speaking (${updated.speakingCompleted ? "✓" : "✗"}), Writing (${updated.writingCompleted ? "✓" : "✗"}) bajarilishi kerak.',
          ),
        ),
      );
    }
  }

  Widget _buildStepBody(_LessonBundle b) {
    switch (_step) {
      case 0:
        return _OverviewSection(detail: b.detail);
      case 1:
        return _VocabularySection(
          vocab: b.vocab,
          onReviewed: () async {
            final updated = await ref
                .read(repositoryProvider)
                .getLessonVocabulary(widget.lessonId);
            if (mounted) {
              setState(() {
                _bundle = _LessonBundle(
                  detail: b.detail,
                  progress: b.progress,
                  vocab: updated,
                  grammar: b.grammar,
                  exercises: b.exercises,
                  roleplays: b.roleplays,
                  writingDraft: b.writingDraft,
                );
              });
            }
          },
        );
      case 2:
        return _DialogueSection(detail: b.detail);
      case 3:
        return _GrammarSection(topics: b.grammar);
      case 4:
        return _ListeningSection(detail: b.detail);
      case 5:
        return _SpeakingSection(
          detail: b.detail,
          completed: b.progress.speakingCompleted,
          onMarkDone: () async {
            await ref.read(repositoryProvider).updateLessonProgress(
                  lessonId: b.detail.lessonId,
                  speakingCompleted: true,
                );
            await _refreshProgress();
          },
        );
      case 6:
        return _ReadingSection(detail: b.detail);
      case 7:
        return _WritingSection(
          detail: b.detail,
          initialDraft: b.writingDraft,
          completed: b.progress.writingCompleted,
          onSubmit: (text) async {
            final repo = ref.read(repositoryProvider);
            await repo.saveWritingDraft(b.detail.lessonId, text);
            await repo.updateLessonProgress(
              lessonId: b.detail.lessonId,
              writingCompleted: text.trim().length >= 8,
            );
            await _refreshProgress();
          },
        );
      case 8:
        return _ExercisesSection(
          lessonId: b.detail.lessonId,
          exercises: b.exercises,
          previousBest: b.progress.exerciseScorePercent,
          onScoreSaved: (pct) async {
            await ref.read(repositoryProvider).updateLessonProgress(
                  lessonId: b.detail.lessonId,
                  exerciseScorePercent: pct,
                );
            await _refreshProgress();
          },
        );
      case 9:
      default:
        return _RoleplayAndSummarySection(
          detail: b.detail,
          roleplays: b.roleplays,
          progress: b.progress,
          onToggleHomework: (hwList) async {
            await ref.read(repositoryProvider).updateLessonProgress(
                  lessonId: b.detail.lessonId,
                  homeworkDone: hwList,
                );
            await _refreshProgress();
          },
        );
    }
  }
}

class _OverviewSection extends StatelessWidget {
  final LessonDetail detail;
  const _OverviewSection({required this.detail});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    Chip(label: Text(detail.levelCode)),
                    Chip(label: Text('${detail.durationMinutes} daqiqa')),
                    Chip(label: Text(detail.topic)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(detail.titleEn,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                Text(detail.titleUz,
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    )),
                const SizedBox(height: 12),
                const Text('Aloqa natijasi (Communication Outcome):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(detail.communicationOutcome),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Dars maqsadlari:',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                ...detail.learningObjectives.map((obj) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle_outline,
                              size: 18, color: AppTheme.successGreen),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(obj['uz'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                Text(obj['en'] ?? '',
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ),
        if (detail.prerequisites.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Oldingi bilim talablari:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  ...detail.prerequisites.map((p) => Text('• $p')),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _VocabularySection extends ConsumerWidget {
  final List<VocabularyItem> vocab;
  final VoidCallback onReviewed;
  const _VocabularySection({required this.vocab, required this.onReviewed});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speech = ref.read(speechServiceProvider);
    final repo = ref.read(repositoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Yangi so\'zlar (${vocab.length} ta)',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ...vocab.map((w) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            w.en,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Talaffuzni tinglash',
                          icon: const Icon(Icons.volume_up_rounded),
                          onPressed: () => speech.speakEnglish(w.en),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Chip(label: Text('IPA: ${w.ipa}')),
                        Chip(label: Text('O\'qilishi: [${w.pronunciationUz}]')),
                        if (w.partOfSpeech.isNotEmpty)
                          Chip(label: Text(w.partOfSpeech)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tarjima: ${w.uz}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('Misol: ${w.exampleEn}'),
                    Text(
                      w.exampleUz,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (w.collocations.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Birikma: ${w.collocations}',
                          style: const TextStyle(fontStyle: FontStyle.italic)),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text('O\'zlashtirish: ${w.masteryScore}%',
                            style: Theme.of(context).textTheme.bodySmall),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            await repo.recordSrsReview(w, SrsRating.easy);
                            onReviewed();
                          },
                          icon: const Icon(Icons.bookmark_added_outlined,
                              size: 18),
                          label: const Text('Eslab qoldim'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _DialogueSection extends ConsumerStatefulWidget {
  final LessonDetail detail;
  const _DialogueSection({required this.detail});

  @override
  ConsumerState<_DialogueSection> createState() => _DialogueSectionState();
}

class _DialogueSectionState extends ConsumerState<_DialogueSection> {
  bool _showUz = true;
  bool _showAnswers = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.detail.dialogue;
    final lines = (d['lines'] as List?) ?? const [];
    final keyExpr = (d['key_expressions'] as List?) ?? const [];
    final compQs = (d['comprehension_questions'] as List?) ?? const [];
    final speech = ref.read(speechServiceProvider);
    final audioPath = widget.detail.dialogueAudioAssetPath;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (audioPath != null) ...[
          AudioPlayerBar(assetPath: audioPath, title: 'Dialog audiosi'),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d['context']?.toString() ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(d['context_uz']?.toString() ?? '',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('O\'zbekcha tarjimani ko\'rsatish'),
                  value: _showUz,
                  onChanged: (v) => setState(() => _showUz = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...lines.whereType<Map>().map((line) {
          final en = line['en']?.toString() ?? '';
          final uz = line['uz']?.toString() ?? '';
          final speaker = line['speaker']?.toString() ?? '';
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('$speaker: $en',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _showUz ? Text(uz) : null,
              trailing: IconButton(
                icon: const Icon(Icons.volume_up_rounded),
                onPressed: () => speech.speakEnglish(en),
              ),
            ),
          );
        }),
        if (keyExpr.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Kalit iboralar:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children:
                        keyExpr.map((e) => Chip(label: Text('$e'))).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (compQs.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Dialog bo\'yicha savollar:',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _showAnswers = !_showAnswers),
                        child: Text(
                            _showAnswers ? 'Javoblarni yopish' : 'Javoblar'),
                      ),
                    ],
                  ),
                  ...compQs.whereType<Map>().map((q) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('• ${q['q']}'),
                            if (_showAnswers)
                              Text('  Javob: ${q['answer']}',
                                  style: const TextStyle(
                                      color: AppTheme.successGreen,
                                      fontWeight: FontWeight.w600)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
        ],
        if ((d['shadowing_task']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.record_voice_over_rounded),
              title: const Text('Shadowing mashqi'),
              subtitle: Text(d['shadowing_task'].toString()),
            ),
          ),
        ],
      ],
    );
  }
}

class _GrammarSection extends StatefulWidget {
  final List<GrammarTopic> topics;
  const _GrammarSection({required this.topics});

  @override
  State<_GrammarSection> createState() => _GrammarSectionState();
}

class _GrammarSectionState extends State<_GrammarSection> {
  bool _showPracticeAnswers = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...widget.topics.map((g) => Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.pattern,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(g.explanationUz),
                    if (g.forms.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Formula va shakllar:',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      ...g.forms.entries.map((e) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('• ${e.key}: ${e.value}'),
                          )),
                    ],
                    if (g.examples.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Misollar:',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      ...g.examples.map((ex) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ex['en'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                Text(ex['uz'] ?? '',
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          )),
                    ],
                    if (g.commonMistakes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('O\'zbek o\'quvchilarining keng tarqalgan xatolari:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.errorRed)),
                      const SizedBox(height: 6),
                      ...g.commonMistakes.map((m) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.errorRed.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('✗ ${m['incorrect']}',
                                    style: const TextStyle(
                                        color: AppTheme.errorRed)),
                                Text('✓ ${m['correct']}',
                                    style: const TextStyle(
                                        color: AppTheme.successGreen,
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 2),
                                Text(m['note_uz'] ?? ''),
                              ],
                            ),
                          )),
                    ],
                    if (g.practice.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Amaliy mashq:',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          TextButton(
                            onPressed: () => setState(() =>
                                _showPracticeAnswers = !_showPracticeAnswers),
                            child: Text(_showPracticeAnswers
                                ? 'Javoblarni yashirish'
                                : 'Javoblarni ko\'rish'),
                          ),
                        ],
                      ),
                      ...g.practice.map((p) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ${p['prompt']}'),
                                if (_showPracticeAnswers)
                                  Text('  Javob: ${p['answer']}',
                                      style: const TextStyle(
                                          color: AppTheme.successGreen,
                                          fontWeight: FontWeight.w600)),
                              ],
                            ),
                          )),
                    ],
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _ListeningSection extends StatefulWidget {
  final LessonDetail detail;
  const _ListeningSection({required this.detail});

  @override
  State<_ListeningSection> createState() => _ListeningSectionState();
}

class _ListeningSectionState extends State<_ListeningSection> {
  bool _showScript = false;
  final Map<int, int> _selected = {};

  @override
  Widget build(BuildContext context) {
    final l = widget.detail.listening;
    final questions = (l['questions'] as List?) ?? const [];
    final difficult = (l['difficult_expressions'] as List?) ?? const [];
    final audioPath = widget.detail.dialogueAudioAssetPath;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (audioPath != null) ...[
          AudioPlayerBar(
              assetPath: audioPath,
              title: 'Listening audio (${l['accent'] ?? 'English'})'),
          const SizedBox(height: 12),
        ],
        Card(
          child: SwitchListTile(
            title: const Text('Audio matnini (script) ko\'rsatish'),
            subtitle: const Text('Avval tinglab tushunishga harakat qiling'),
            value: _showScript,
            onChanged: (v) => setState(() => _showScript = v),
          ),
        ),
        if (_showScript) ...[
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(l['script']?.toString() ?? ''),
            ),
          ),
        ],
        if (difficult.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Qiyin iboralar:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  ...difficult.whereType<Map>().map(
                      (e) => Text('• ${e['en']} — ${e['uz']}')),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Text('Tinglab tushunish savollari:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (int i = 0; i < questions.length; i++)
          Builder(builder: (context) {
            final q = Map<String, dynamic>.from(questions[i] as Map);
            final opts = (q['options'] as List?) ?? const [];
            final correct = (q['correct_index'] as num?)?.toInt() ?? 0;
            final chosen = _selected[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}. ${q['q']}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    for (int oi = 0; oi < opts.length; oi++)
                      RadioListTile<int>(
                        dense: true,
                        value: oi,
                        groupValue: chosen,
                        title: Text(opts[oi].toString()),
                        onChanged: (v) => setState(() => _selected[i] = v!),
                      ),
                    if (chosen != null)
                      Text(
                        chosen == correct
                            ? '✓ To\'g\'ri! ${q['explanation_uz'] ?? ''}'
                            : '✗ Noto\'g\'ri. To\'g\'ri javob: ${opts[correct]}. ${q['explanation_uz'] ?? ''}',
                        style: TextStyle(
                          color: chosen == correct
                              ? AppTheme.successGreen
                              : AppTheme.errorRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _SpeakingSection extends ConsumerStatefulWidget {
  final LessonDetail detail;
  final bool completed;
  final VoidCallback onMarkDone;

  const _SpeakingSection({
    required this.detail,
    required this.completed,
    required this.onMarkDone,
  });

  @override
  ConsumerState<_SpeakingSection> createState() => _SpeakingSectionState();
}

class _SpeakingSectionState extends ConsumerState<_SpeakingSection> {
  bool? _sttSupported;
  bool _listening = false;
  String _recognized = '';
  double? _matchScore;

  @override
  void initState() {
    super.initState();
    _checkStt();
  }

  Future<void> _checkStt() async {
    final ok = await ref.read(speechServiceProvider).checkSttCapability();
    if (mounted) setState(() => _sttSupported = ok);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.detail.speaking;
    final repeatList = (s['repeat_after_me'] as List?) ?? const [];
    final qaList = (s['question_answer'] as List?) ?? const [];
    final construct = (s['sentence_construction'] as List?) ?? const [];
    final speech = ref.read(speechServiceProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Talaffuzga e\'tibor:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(s['pronunciation_focus']?.toString() ?? ''),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Qaytarish mashqi (Repeat after me):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...repeatList.map((phrase) {
                  final text = phrase.toString();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(text),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Tinglash (TTS)',
                          icon: const Icon(Icons.volume_up_rounded),
                          onPressed: () => speech.speakEnglish(text),
                        ),
                        if (_sttSupported == true)
                          IconButton(
                            tooltip: 'Mikrofon orqali tekshirish',
                            icon: Icon(
                              _listening ? Icons.stop : Icons.mic_rounded,
                              color: _listening ? AppTheme.errorRed : null,
                            ),
                            onPressed: () async {
                              if (_listening) {
                                await speech.stopListening();
                                setState(() => _listening = false);
                              } else {
                                setState(() {
                                  _listening = true;
                                  _recognized = '';
                                  _matchScore = null;
                                });
                                await speech.startListening(
                                  onResult: (heard) {
                                    if (!mounted) return;
                                    setState(() {
                                      _recognized = heard;
                                      _matchScore =
                                          speech.compareTranscript(text, heard);
                                    });
                                  },
                                );
                              }
                            },
                          ),
                      ],
                    ),
                  );
                }),
                if (_sttSupported == false)
                  Text(
                    'Eslatma: Qurilmada nutqni tanish (Speech-to-Text) mavjud emas; TTS tinglash va ovoz chiqarib takrorlash orqali mashq qiling.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (_recognized.isNotEmpty) ...[
                  const Divider(),
                  Text('Eshitildi: "$_recognized"'),
                  if (_matchScore != null)
                    Text('Moslik: ${_matchScore!.round()}%'),
                ],
              ],
            ),
          ),
        ),
        if (qaList.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Savol-javob mashqi:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  ...qaList.whereType<Map>().map((qa) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Savol: ${qa['q']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            Text('Namuna javob: ${qa['model_answer']}'),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
        ],
        if (construct.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Gap tuzish topshirig\'i:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  ...construct.map((c) => Text('• $c')),
                ],
              ),
            ),
          ),
        ],
        if ((s['short_monologue']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              title: const Text('Qisqa monolog'),
              subtitle: Text(s['short_monologue'].toString()),
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: widget.completed ? null : widget.onMarkDone,
            icon: Icon(widget.completed
                ? Icons.check_circle_rounded
                : Icons.mic_none_rounded),
            label: Text(widget.completed
                ? 'Speaking mashqi bajarildi'
                : 'Gapirish mashqini bajardim'),
          ),
        ),
      ],
    );
  }
}

class _ReadingSection extends StatefulWidget {
  final LessonDetail detail;
  const _ReadingSection({required this.detail});

  @override
  State<_ReadingSection> createState() => _ReadingSectionState();
}

class _ReadingSectionState extends State<_ReadingSection> {
  bool _showUz = false;
  bool _showAnswers = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.detail.reading;
    final audioPath = widget.detail.readingAudioAssetPath;
    final keyVocab = (r['key_vocabulary'] as List?) ?? const [];
    final allQs = [
      ...(r['main_idea_questions'] as List? ?? const []),
      ...(r['specific_information_questions'] as List? ?? const []),
      ...(r['inference_questions'] as List? ?? const []),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (audioPath != null) ...[
          AudioPlayerBar(assetPath: audioPath, title: 'Reading audiosi'),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r['title']?.toString() ?? 'Reading',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text(r['text_en']?.toString() ?? '',
                    style: const TextStyle(fontSize: 16, height: 1.5)),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('O\'zbekcha tarjimani ko\'rsatish'),
                  value: _showUz,
                  onChanged: (v) => setState(() => _showUz = v),
                ),
                if (_showUz) ...[
                  const Divider(),
                  Text(r['text_uz']?.toString() ?? '',
                      style: const TextStyle(height: 1.45)),
                ],
              ],
            ),
          ),
        ),
        if (keyVocab.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: keyVocab.map((w) => Chip(label: Text('$w'))).toList(),
          ),
        ],
        if (allQs.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Matn bo\'yicha savollar:',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _showAnswers = !_showAnswers),
                        child: Text(
                            _showAnswers ? 'Yashirish' : 'Javoblarni ko\'rish'),
                      ),
                    ],
                  ),
                  ...allQs.whereType<Map>().map((q) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('• ${q['q']}'),
                            if (_showAnswers)
                              Text('  Javob: ${q['answer']}',
                                  style: const TextStyle(
                                      color: AppTheme.successGreen,
                                      fontWeight: FontWeight.w600)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _WritingSection extends StatefulWidget {
  final LessonDetail detail;
  final String initialDraft;
  final bool completed;
  final Future<void> Function(String text) onSubmit;

  const _WritingSection({
    required this.detail,
    required this.initialDraft,
    required this.completed,
    required this.onSubmit,
  });

  @override
  State<_WritingSection> createState() => _WritingSectionState();
}

class _WritingSectionState extends State<_WritingSection> {
  late final TextEditingController _ctrl;
  bool _showModel = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialDraft);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.detail.writing;
    final criteria = (w['assessment_criteria'] as List?) ?? const [];
    final mistakes = (w['common_mistakes'] as List?) ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Yozuv topshirig\'i (Writing):',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(w['task_uz']?.toString() ?? ''),
                if (criteria.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Baholash mezonlari:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  ...criteria.map((c) => Text('• $c')),
                ],
                if (mistakes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Oldini olish kerak bo\'lgan xatolar:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  ...mistakes.map((m) => Text('• $m')),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _ctrl,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Javobingizni shu yerga yozing...',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _saving
                    ? null
                    : () async {
                        if (_ctrl.text.trim().length < 8) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Iltimos, kamida bir nechta so\'z yozing.')),
                          );
                          return;
                        }
                        setState(() => _saving = true);
                        await widget.onSubmit(_ctrl.text);
                        if (!context.mounted) return;
                        setState(() => _saving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Yozma ishingiz saqlandi!')),
                        );
                      },
                icon: const Icon(Icons.save_rounded),
                label: Text(widget.completed ? 'Yangilash' : 'Saqlash va topshirish'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => setState(() => _showModel = !_showModel),
              child: Text(_showModel ? 'Yashirish' : 'Namuna javob'),
            ),
          ],
        ),
        if (_showModel) ...[
          const SizedBox(height: 10),
          Card(
            color: AppTheme.successGreen.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Namuna javob:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(w['model_answer']?.toString() ?? ''),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ExercisesSection extends StatefulWidget {
  final String lessonId;
  final List<ExerciseItem> exercises;
  final double previousBest;
  final Future<void> Function(double percent) onScoreSaved;

  const _ExercisesSection({
    required this.lessonId,
    required this.exercises,
    required this.previousBest,
    required this.onScoreSaved,
  });

  @override
  State<_ExercisesSection> createState() => _ExercisesSectionState();
}

class _ExercisesSectionState extends State<_ExercisesSection> {
  final Map<String, int> _mcAnswers = {};
  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, List<String>> _sbSelected = {};
  bool _checked = false;
  double _lastScore = 0;

  @override
  void initState() {
    super.initState();
    for (final ex in widget.exercises) {
      if (ex.exerciseType == 'fill_in_blank' ||
          ex.exerciseType == 'translation') {
        _textCtrls[ex.exerciseId] = TextEditingController();
      } else if (ex.exerciseType == 'sentence_building') {
        _sbSelected[ex.exerciseId] = [];
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _norm(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.?!,]+$'), '');

  bool _isCorrect(ExerciseItem ex) {
    switch (ex.exerciseType) {
      case 'multiple_choice':
        return _mcAnswers[ex.exerciseId] == ex.correctIndex;
      case 'sentence_building':
        final built = (_sbSelected[ex.exerciseId] ?? []).join(' ');
        return _norm(built) == _norm(ex.expectedAnswer);
      case 'fill_in_blank':
      case 'translation':
        return _norm(_textCtrls[ex.exerciseId]?.text ?? '') ==
            _norm(ex.expectedAnswer);
      default:
        return false;
    }
  }

  Future<void> _gradeAll() async {
    int correctCount = 0;
    for (final ex in widget.exercises) {
      if (_isCorrect(ex)) correctCount++;
    }
    final pct = widget.exercises.isEmpty
        ? 100.0
        : (correctCount / widget.exercises.length) * 100.0;
    setState(() {
      _checked = true;
      _lastScore = pct;
    });
    await widget.onScoreSaved(pct);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: ListTile(
            title: Text('Interaktiv mashqlar (${widget.exercises.length} ta)'),
            subtitle: Text(
              'O\'tish mezoni: 80% • Eng yaxshi natija: ${widget.previousBest.round()}%',
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < widget.exercises.length; i++)
          _buildExerciseCard(i, widget.exercises[i]),
        const SizedBox(height: 12),
        if (_checked)
          Card(
            color: _lastScore >= 80
                ? AppTheme.successGreen.withValues(alpha: 0.12)
                : AppTheme.warmAmber.withValues(alpha: 0.12),
            child: ListTile(
              leading: Icon(
                _lastScore >= 80
                    ? Icons.emoji_events_rounded
                    : Icons.refresh_rounded,
                color: _lastScore >= 80
                    ? AppTheme.successGreen
                    : AppTheme.warmAmber,
              ),
              title: Text('Natijangiz: ${_lastScore.round()}%'),
              subtitle: Text(_lastScore >= 80
                  ? 'Ajoyib! Mashqlar bosqichi muvaffaqiyatli o\'tildi.'
                  : 'Kamida 80% to\'plang va qayta tekshiring.'),
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _gradeAll,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Javoblarni tekshirish va saqlash'),
          ),
        ),
      ],
    );
  }

  Widget _buildExerciseCard(int idx, ExerciseItem ex) {
    final correct = _checked ? _isCorrect(ex) : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${idx + 1}. ${ex.prompt}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (ex.exerciseType == 'multiple_choice')
              for (int oi = 0; oi < ex.options.length; oi++)
                RadioListTile<int>(
                  dense: true,
                  value: oi,
                  groupValue: _mcAnswers[ex.exerciseId],
                  title: Text(ex.options[oi]),
                  onChanged: (v) =>
                      setState(() => _mcAnswers[ex.exerciseId] = v!),
                ),
            if (ex.exerciseType == 'fill_in_blank' ||
                ex.exerciseType == 'translation')
              TextField(
                controller: _textCtrls[ex.exerciseId],
                decoration: const InputDecoration(
                  hintText: 'Javobingizni kiriting...',
                ),
              ),
            if (ex.exerciseType == 'sentence_building') ...[
              Builder(builder: (context) {
                final chosen = _sbSelected[ex.exerciseId] ?? [];
                final remaining = List<String>.from(ex.words);
                for (final w in chosen) {
                  remaining.remove(w);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border:
                            Border.all(color: Theme.of(context).dividerColor),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: chosen.isEmpty
                          ? const Text('Pastdagi so\'zlarni ketma-ket bosing')
                          : Wrap(
                              spacing: 6,
                              children: chosen
                                  .asMap()
                                  .entries
                                  .map((entry) => InputChip(
                                        label: Text(entry.value),
                                        onDeleted: () {
                                          setState(() {
                                            chosen.removeAt(entry.key);
                                          });
                                        },
                                      ))
                                  .toList(),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: remaining
                          .map((w) => ActionChip(
                                label: Text(w),
                                onPressed: () {
                                  setState(() {
                                    chosen.add(w);
                                  });
                                },
                              ))
                          .toList(),
                    ),
                  ],
                );
              }),
            ],
            if (_checked) ...[
              const SizedBox(height: 8),
              Text(
                correct == true
                    ? '✓ To\'g\'ri! ${ex.explanationUz}'
                    : '✗ To\'g\'ri javob: ${ex.expectedAnswer}. ${ex.explanationUz}',
                style: TextStyle(
                  color: correct == true
                      ? AppTheme.successGreen
                      : AppTheme.errorRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoleplayAndSummarySection extends StatelessWidget {
  final LessonDetail detail;
  final List<AiRoleplay> roleplays;
  final LessonProgress progress;
  final Future<void> Function(List<int> homeworkDone) onToggleHomework;

  const _RoleplayAndSummarySection({
    required this.detail,
    required this.roleplays,
    required this.progress,
    required this.onToggleHomework,
  });

  @override
  Widget build(BuildContext context) {
    final summary = detail.lessonSummary;
    final checklist = (summary['checklist'] as List?) ?? const [];
    final keyExpr = (summary['useful_expressions'] as List?) ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('AI Roleplay ssenariylari',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...roleplays.map((rp) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rp.scenario,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                        'Rollar: AI — ${rp.aiRole} | Siz — ${rp.learnerRole}'),
                    Text('Maqsad: ${rp.goal}'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: rp.usefulExpressions
                          .map((e) => Chip(label: Text(e)))
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AiTutorScreen(
                              initialRoleplay: rp,
                              initialLessonId: detail.lessonId,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.smart_toy_outlined),
                      label: const Text('AI Ustoz bilan roleplay qilish'),
                    ),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Dars yakuniy takrorlash',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                    'Asosiy grammatika: ${summary['main_grammar'] ?? ''}'),
                const SizedBox(height: 6),
                if (keyExpr.isNotEmpty)
                  Text('Foydali iboralar: ${keyExpr.join(' • ')}'),
                const SizedBox(height: 8),
                ...checklist
                    .map((c) => Text('✓ $c', style: const TextStyle(height: 1.4))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Uyga vazifa',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                for (int i = 0; i < detail.homework.length; i++)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: progress.homeworkDone.contains(i),
                    title: Text(detail.homework[i]),
                    onChanged: (checked) {
                      final updated = List<int>.from(progress.homeworkDone);
                      if (checked == true && !updated.contains(i)) {
                        updated.add(i);
                      } else {
                        updated.remove(i);
                      }
                      onToggleHomework(updated);
                    },
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: progress.isMastered
              ? AppTheme.successGreen.withValues(alpha: 0.12)
              : AppTheme.primaryBlue.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Darsni yakunlash talablari:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                    '• Mashqlar >= 80%: ${progress.exerciseScorePercent.round()}%'),
                Text(
                    '• Speaking bajarildi: ${progress.speakingCompleted ? "Ha" : "Yo\'q"}'),
                Text(
                    '• Writing bajarildi: ${progress.writingCompleted ? "Ha" : "Yo\'q"}'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
