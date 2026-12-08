import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/vocabulary_model.dart';
import '../providers/app_providers.dart';
import '../services/srs_service.dart';
import '../theme/app_theme.dart';
import 'srs_review_screen.dart';

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({super.key});

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  String _level = 'ALL';
  String _topic = 'ALL';
  String _status = 'all'; // all, mastered, unlearned, due
  String _search = '';
  List<String> _topics = ['ALL'];
  List<VocabularyItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTopicsAndWords();
  }

  Future<void> _loadTopicsAndWords() async {
    setState(() => _loading = true);
    final repo = ref.read(repositoryProvider);
    final topics = await repo.getVocabularyTopics(levelCode: _level);
    final validTopic = topics.contains(_topic) ? _topic : 'ALL';
    final words = await repo.searchVocabulary(
      levelCode: _level,
      topic: validTopic,
      statusFilter: _status,
      search: _search,
      limit: 120,
    );
    if (!mounted) return;
    setState(() {
      _topics = ['ALL', ...topics];
      _topic = validTopic;
      _items = words;
      _loading = false;
    });
  }

  Future<void> _reloadWords() async {
    setState(() => _loading = true);
    final words = await ref.read(repositoryProvider).searchVocabulary(
          levelCode: _level,
          topic: _topic,
          statusFilter: _status,
          search: _search,
          limit: 120,
        );
    if (!mounted) return;
    setState(() {
      _items = words;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final speech = ref.read(speechServiceProvider);
    final repo = ref.read(repositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lug\'at (10,560 so\'z)'),
        actions: [
          FilledButton.tonalIcon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SrsReviewScreen()),
              );
              _reloadWords();
            },
            icon: const Icon(Icons.style_rounded, size: 18),
            label: const Text('SRS Takrorlash'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Inglizcha yoki o\'zbekcha so\'z qidirish...',
              ),
              onChanged: (v) {
                _search = v;
                _reloadWords();
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                for (final lv in ['ALL', 'A1', 'A2', 'B1', 'B2', 'C1'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(lv == 'ALL' ? 'Barchasi' : lv),
                      selected: _level == lv,
                      onSelected: (_) {
                        _level = lv;
                        _loadTopicsAndWords();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _topic,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Mavzu',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: _topics
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(t == 'ALL' ? 'Barcha mavzular' : t,
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      _topic = v;
                      _reloadWords();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _status,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Holati',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('Barchasi')),
                      DropdownMenuItem(
                          value: 'mastered', child: Text('O\'zlashtirilgan')),
                      DropdownMenuItem(
                          value: 'unlearned', child: Text('O\'rganilmagan')),
                      DropdownMenuItem(
                          value: 'due', child: Text('Takrorlash kerak')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _status = v;
                      _reloadWords();
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? const Center(
                        child: Text('Ushbu filtr bo\'yicha so\'z topilmadi.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        itemBuilder: (context, idx) {
                          final w = _items[idx];
                          final color = AppTheme.cefrColor(w.levelCode);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          w.levelCode,
                                          style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          w.en,
                                          style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Tinglash',
                                        icon: const Icon(
                                            Icons.volume_up_rounded),
                                        onPressed: () =>
                                            speech.speakEnglish(w.en),
                                      ),
                                    ],
                                  ),
                                  Text('${w.ipa}  •  [${w.pronunciationUz}]',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  const SizedBox(height: 6),
                                  Text(w.uz,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      )),
                                  const SizedBox(height: 4),
                                  Text('${w.exampleEn} — ${w.exampleUz}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Chip(
                                        label: Text(w.topic),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      const SizedBox(width: 6),
                                      Chip(
                                        label: Text(w.isMastered
                                            ? 'O\'zlashtirilgan (${w.masteryScore}%)'
                                            : (w.isLearned
                                                ? 'Jarayonda (${w.masteryScore}%)'
                                                : 'Yangi')),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      const Spacer(),
                                      TextButton(
                                        onPressed: () async {
                                          await repo.recordSrsReview(
                                              w, SrsRating.easy);
                                          _reloadWords();
                                        },
                                        child: const Text('Takrorladim'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
