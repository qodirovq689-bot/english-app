import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/roleplay_model.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class AiTutorScreen extends ConsumerStatefulWidget {
  final AiRoleplay? initialRoleplay;
  final String? initialLessonId;

  const AiTutorScreen({
    super.key,
    this.initialRoleplay,
    this.initialLessonId,
  });

  @override
  ConsumerState<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends ConsumerState<AiTutorScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  String _cefrLevel = 'A1';
  AiRoleplay? _activeRoleplay;
  AiTutorTask? _lessonTask;
  List<AiChatMessage> _messages = [];
  List<String> _weakAreas = [];
  bool _hasApiKey = false;
  bool _sending = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _activeRoleplay = widget.initialRoleplay;
    _init();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final repo = ref.read(repositoryProvider);
    final tutorSvc = ref.read(aiTutorServiceProvider);

    final profile = await repo.getProfile();
    final lessonId = widget.initialLessonId ?? profile.lastLessonId;
    final task =
        lessonId == null ? null : await repo.getLessonTutorTask(lessonId);
    final history =
        await repo.getChatHistory(roleplayId: _activeRoleplay?.roleplayId);
    final recs = await repo.getWeakAreaRecommendations();
    final apiKey = await tutorSvc.getApiKey();

    if (history.isEmpty) {
      final greeting = _activeRoleplay != null
          ? 'Hello! I am your ${_activeRoleplay!.aiRole} (${_activeRoleplay!.scenario}). Your goal: ${_activeRoleplay!.goal}. Please start!'
          : 'Hello ${profile.firstName}! I am your English AI Tutor (${profile.currentLevel}). Write any sentence in English and I will help you in English & Uzbek!';
      await repo.saveChatMessage(
        lessonId: lessonId,
        roleplayId: _activeRoleplay?.roleplayId,
        sender: 'tutor',
        messageText: greeting,
        feedbackUz: _activeRoleplay != null
            ? 'Foydali iboralar: ${_activeRoleplay!.usefulExpressions.join(", ")}'
            : 'Oflayn rejimda ham ishlaydi; xohlasangiz yuqoridagi kalit belgisi orqali onlayn API ulang.',
      );
    }

    final refreshed =
        await repo.getChatHistory(roleplayId: _activeRoleplay?.roleplayId);
    if (!mounted) return;
    setState(() {
      _cefrLevel = profile.currentLevel;
      _lessonTask = task;
      _messages = refreshed;
      _weakAreas = recs;
      _hasApiKey = apiKey != null && apiKey.isNotEmpty;
      _loading = false;
    });
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    _msgCtrl.clear();
    setState(() => _sending = true);

    final repo = ref.read(repositoryProvider);
    final tutorSvc = ref.read(aiTutorServiceProvider);
    final speech = ref.read(speechServiceProvider);
    final lessonId = widget.initialLessonId ?? _lessonTask?.lessonId;

    await repo.saveChatMessage(
      lessonId: lessonId,
      roleplayId: _activeRoleplay?.roleplayId,
      sender: 'user',
      messageText: text,
    );

    final reply = await tutorSvc.generateReply(
      userMessage: text,
      cefrLevel: _cefrLevel,
      roleplay: _activeRoleplay,
      task: _lessonTask,
    );

    await repo.saveChatMessage(
      lessonId: lessonId,
      roleplayId: _activeRoleplay?.roleplayId,
      sender: 'tutor',
      messageText: reply.englishReply,
      feedbackUz: reply.uzbekFeedback,
    );

    final refreshed =
        await repo.getChatHistory(roleplayId: _activeRoleplay?.roleplayId);
    if (!mounted) return;
    setState(() {
      _messages = refreshed;
      _sending = false;
    });
    speech.speakEnglish(reply.englishReply);
  }

  Future<void> _openApiConfigDialog() async {
    final tutorSvc = ref.read(aiTutorServiceProvider);
    final cfg = await tutorSvc.getApiConfig();
    if (!mounted) return;
    final keyCtrl = TextEditingController(text: cfg['apiKey']);
    final endpointCtrl = TextEditingController(text: cfg['endpoint']);
    final modelCtrl = TextEditingController(text: cfg['model']);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AI Tutor API sozlamalari (ixtiyoriy)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'API kalitingiz qurilmaning xavfsiz xotirasida (FlutterSecureStorage) saqlanadi. Kalitsiz ham oflayn AI ustoz ishlaydi.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: keyCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'API Key'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: endpointCtrl,
                decoration: const InputDecoration(labelText: 'Endpoint URL'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: modelCtrl,
                decoration: const InputDecoration(labelText: 'Model nomi'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () async {
              await tutorSvc.saveApiConfig(
                apiKey: keyCtrl.text,
                endpoint: endpointCtrl.text,
                model: modelCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              setState(() => _hasApiKey = keyCtrl.text.trim().isNotEmpty);
            },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final speech = ref.read(speechServiceProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_activeRoleplay != null
                ? 'Roleplay: ${_activeRoleplay!.aiRole}'
                : 'AI Ingliz Tili Ustozi'),
            Text(
              'Daraja: $_cefrLevel • ${_hasApiKey ? "Onlayn API + Oflayn" : "Oflayn rejim"}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Zaif tomonlar tahlili',
            icon: const Icon(Icons.insights_rounded),
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Tavsiya etilgan mashqlar'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _weakAreas
                        .map((w) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text('• $w'),
                            ))
                        .toList(),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Yopish'),
                    ),
                  ],
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'API kalit sozlamalari',
            icon: Icon(_hasApiKey ? Icons.vpn_key : Icons.vpn_key_outlined),
            onPressed: _openApiConfigDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_activeRoleplay != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: AppTheme.secondaryTeal.withValues(alpha: 0.1),
                    child: Text(
                      'Ssenariy: ${_activeRoleplay!.scenario} | Maqsad: ${_activeRoleplay!.goal}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, idx) {
                      final m = _messages[idx];
                      final isUser = m.sender == 'user';
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.82,
                          ),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isUser
                                ? AppTheme.primaryBlue
                                : Theme.of(context).cardTheme.color,
                            borderRadius: BorderRadius.circular(14),
                            border: isUser
                                ? null
                                : Border.all(
                                    color: Theme.of(context).dividerColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      m.messageText,
                                      style: TextStyle(
                                        color: isUser ? Colors.white : null,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (!isUser)
                                    IconButton(
                                      iconSize: 18,
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.volume_up_rounded),
                                      onPressed: () =>
                                          speech.speakEnglish(m.messageText),
                                    ),
                                ],
                              ),
                              if (m.feedbackUz != null &&
                                  m.feedbackUz!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  m.feedbackUz!,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _msgCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Ingliz tilida yozing...',
                            ),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _sending ? null : _send,
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
