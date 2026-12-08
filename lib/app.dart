import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/app_providers.dart';
import 'screens/home_shell.dart';
import 'theme/app_theme.dart';

class EnglishLearningApp extends ConsumerStatefulWidget {
  const EnglishLearningApp({super.key});

  @override
  ConsumerState<EnglishLearningApp> createState() => _EnglishLearningAppState();
}

class _EnglishLearningAppState extends ConsumerState<EnglishLearningApp> {
  @override
  void initState() {
    super.initState();
    _syncSavedTheme();
  }

  Future<void> _syncSavedTheme() async {
    try {
      final profile = await ref.read(repositoryProvider).getProfile();
      final mode = switch (profile.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      ref.read(themeModeProvider.notifier).state = mode;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'Ingliz Tili A1–C1',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const HomeShell(),
    );
  }
}
