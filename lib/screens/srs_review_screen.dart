import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/vocabulary_model.dart';
import '../providers/app_providers.dart';
import '../services/srs_service.dart';
import '../theme/app_theme.dart';

class SrsReviewScreen extends ConsumerStatefulWidget {
  const SrsReviewScreen({super.key});

  @override
  ConsumerState<SrsReviewScreen> createState() => _SrsReviewScreenState();
}

class _SrsReviewScreenState extends ConsumerState<SrsReviewScreen> {
  List<VocabularyItem> _queue = [];
  int _index = 0;
  bool _revealed = false;
  bool _loading = true;
  int _reviewedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  Future<void> _loadQueue() async {
    final items = await ref.read(repositoryProvider).getDueSrsVocabulary();
    if (!mounted) return;
    setState(() {
      _queue = items;
      _index = 0;
      _revealed = false;
      _loading = false;
    });
  }

  Future<void> _rate(SrsRating rating) async {
    final item = _queue[_index];
    final calc =
        await ref.read(repositoryProvider).recordSrsReview(item, rating);
    if (!mounted) return;
    setState(() {
      _reviewedCount++;
      if (rating == SrsRating.forgot) {
        _queue.add(item);
      }
      _index++;
      _revealed = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 1),
        content: Text(
          'Keyingi takrorlash: ${SrsService.formatIntervalUz(calc.interval)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final speech = ref.read(speechServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Interval Takrorlash (SRS)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _index >= _queue.length
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_rounded,
                            size: 64, color: AppTheme.successGreen),
                        const SizedBox(height: 12),
                        Text(
                          _reviewedCount > 0
                              ? 'Ajoyib! $_reviewedCount ta so\'z takrorlandi.'
                              : 'Hozircha takrorlash uchun so\'z yo\'q.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Ortga qaytish'),
                        ),
                      ],
                    ),
                  ),
                )
              : Builder(builder: (context) {
                  final card = _queue[_index];
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        LinearProgressIndicator(
                          value: (_index + 1) / _queue.length,
                        ),
                        const SizedBox(height: 8),
                        Text('${_index + 1} / ${_queue.length}'),
                        const SizedBox(height: 16),
                        Expanded(
                          child: Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () =>
                                  setState(() => _revealed = !_revealed),
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Chip(label: Text(card.levelCode)),
                                    const SizedBox(height: 16),
                                    Text(
                                      card.en,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 30,
                                          fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${card.ipa} • [${card.pronunciationUz}]',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    const SizedBox(height: 12),
                                    IconButton.filledTonal(
                                      icon:
                                          const Icon(Icons.volume_up_rounded),
                                      onPressed: () =>
                                          speech.speakEnglish(card.en),
                                    ),
                                    const SizedBox(height: 20),
                                    if (!_revealed)
                                      Text(
                                        'Tarjimani ko\'rish uchun kartaga bosing',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      )
                                    else ...[
                                      const Divider(),
                                      const SizedBox(height: 10),
                                      Text(
                                        card.uz,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(card.exampleEn,
                                          textAlign: TextAlign.center),
                                      Text(card.exampleUz,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (!_revealed)
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () =>
                                  setState(() => _revealed = true),
                              child: const Text('Javobni ko\'rsatish'),
                            ),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.errorRed),
                                  onPressed: () => _rate(SrsRating.forgot),
                                  child: const Text('Eslay olmadim',
                                      textAlign: TextAlign.center),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.warmAmber),
                                  onPressed: () => _rate(SrsRating.hard),
                                  child: const Text('Biroz qiynaldim',
                                      textAlign: TextAlign.center),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.successGreen),
                                  onPressed: () => _rate(SrsRating.easy),
                                  child: const Text('Oson esladim',
                                      textAlign: TextAlign.center),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  );
                }),
    );
  }
}
