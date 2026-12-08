import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/grammar_model.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class GrammarScreen extends ConsumerStatefulWidget {
  const GrammarScreen({super.key});

  @override
  ConsumerState<GrammarScreen> createState() => _GrammarScreenState();
}

class _GrammarScreenState extends ConsumerState<GrammarScreen> {
  String _level = 'A1';
  String _search = '';
  List<GrammarTopic> _topics = [];
  bool _loading = true;
  final Set<String> _revealedPractice = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await ref
        .read(repositoryProvider)
        .getGrammarTopics(levelCode: _level, search: _search);
    if (!mounted) return;
    setState(() {
      _topics = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Grammatika (A1–C1)')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Grammatika mavzusini qidirish...',
              ),
              onChanged: (v) {
                _search = v;
                _load();
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                for (final lv in ['A1', 'A2', 'B1', 'B2', 'C1', 'ALL'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(lv == 'ALL' ? 'Barchasi' : lv),
                      selected: _level == lv,
                      onSelected: (_) {
                        _level = lv;
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _topics.length,
                    itemBuilder: (context, idx) {
                      final g = _topics[idx];
                      final color = AppTheme.cefrColor(g.levelCode);
                      final showAns = _revealedPractice.contains(g.grammarId);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ExpansionTile(
                          leading: CircleAvatar(
                            backgroundColor: color.withValues(alpha: 0.15),
                            child: Text(
                              g.levelCode,
                              style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12),
                            ),
                          ),
                          title: Text(g.pattern,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(g.lessonId),
                          childrenPadding: const EdgeInsets.all(16),
                          children: [
                            Text(g.explanationUz),
                            if (g.forms.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text('Formula:',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              ...g.forms.entries.map((e) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text('• ${e.key}: ${e.value}'),
                                  )),
                            ],
                            if (g.examples.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text('Misollar:',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              ...g.examples.map((ex) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                        '• ${ex['en']} — ${ex['uz']}'),
                                  )),
                            ],
                            if (g.commonMistakes.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text('Keng tarqalgan xatolar:',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.errorRed)),
                              ),
                              ...g.commonMistakes.map((m) => Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.only(top: 6),
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.errorRed
                                          .withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                        '✗ ${m['incorrect']}\n✓ ${m['correct']}\n${m['note_uz']}'),
                                  )),
                            ],
                            if (g.practice.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text('Mashqlar:',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold)),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        if (showAns) {
                                          _revealedPractice.remove(g.grammarId);
                                        } else {
                                          _revealedPractice.add(g.grammarId);
                                        }
                                      });
                                    },
                                    child: Text(showAns
                                        ? 'Yashirish'
                                        : 'Javoblarni ko\'rish'),
                                  ),
                                ],
                              ),
                              ...g.practice.map((p) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(showAns
                                        ? '• ${p['prompt']}\n  ✓ ${p['answer']}'
                                        : '• ${p['prompt']}'),
                                  )),
                            ],
                          ],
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
