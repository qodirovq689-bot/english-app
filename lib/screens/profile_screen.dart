import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_profile_model.dart';
import '../providers/app_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  String _level = 'A1';
  int _dailyGoal = 15;
  String _themeMode = 'system';
  bool _loading = true;
  String? _backupPath;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await ref.read(repositoryProvider).getProfile();
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = p.firstName;
      _level = p.currentLevel;
      _dailyGoal = p.dailyGoalMinutes;
      _themeMode = p.themeMode;
      _loading = false;
    });
  }

  Future<void> _save() async {
    await ref.read(repositoryProvider).updateProfile(
          firstName: _nameCtrl.text,
          currentLevel: _level,
          dailyGoalMinutes: _dailyGoal,
          themeMode: _themeMode,
        );
    ref.read(themeModeProvider.notifier).state = _toThemeMode(_themeMode);
    ref.invalidate(userProfileProvider);
    ref.invalidate(dashboardSummaryProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profil sozlamalari saqlandi!')),
    );
  }

  ThemeMode _toThemeMode(String mode) {
    switch (mode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> _exportBackup() async {
    final path = await ref.read(repositoryProvider).exportUserBackup();
    if (!mounted) return;
    setState(() => _backupPath = path);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Zaxira nusxa saqlandi: $path')),
    );
  }

  Future<void> _restoreLastBackup() async {
    if (_backupPath == null || !File(_backupPath!).existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Avval zaxira nusxa eksport qiling.')),
      );
      return;
    }
    final content = await File(_backupPath!).readAsString();
    final count = await ref.read(repositoryProvider).importUserBackup(content);
    ref.invalidate(userProfileProvider);
    ref.invalidate(dashboardSummaryProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count ta yozuv muvaffaqiyatli tiklandi.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profAsync = ref.watch(userProfileProvider);
    final profile = profAsync.valueOrNull ?? const UserProfile();

    return Scaffold(
      appBar: AppBar(title: const Text('Profil va Sozlamalar')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_rounded),
                    ),
                    title: Text(profile.firstName),
                    subtitle: Text(
                      'Daraja: ${profile.currentLevel} • Seriya: ${profile.streakDays} kun • ${profile.totalXp} XP',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Ismingiz'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _level,
                  decoration:
                      const InputDecoration(labelText: 'Joriy CEFR darajasi'),
                  items: ['A1', 'A2', 'B1', 'B2', 'C1']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _level = v ?? 'A1'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _dailyGoal,
                  decoration: const InputDecoration(
                      labelText: 'Kunlik o\'quv maqsadi'),
                  items: const [10, 15, 20, 30, 45, 60]
                      .map((m) => DropdownMenuItem(
                          value: m, child: Text('$m daqiqa / kun')))
                      .toList(),
                  onChanged: (v) => setState(() => _dailyGoal = v ?? 15),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _themeMode,
                  decoration: const InputDecoration(labelText: 'Ilova mavzusi'),
                  items: const [
                    DropdownMenuItem(
                        value: 'system', child: Text('Tizim bo\'yicha')),
                    DropdownMenuItem(value: 'light', child: Text('Yorug\' rejim')),
                    DropdownMenuItem(
                        value: 'dark', child: Text('Qorong\'i rejim')),
                  ],
                  onChanged: (v) => setState(() => _themeMode = v ?? 'system'),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Sozlamalarni saqlash'),
                ),
                const SizedBox(height: 20),
                const Text('Ma\'lumotlarni zaxiralash (JSON):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _exportBackup,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Eksport qilish'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _restoreLastBackup,
                        icon: const Icon(Icons.restore_rounded),
                        label: const Text('Tiklash'),
                      ),
                    ),
                  ],
                ),
                if (_backupPath != null) ...[
                  const SizedBox(height: 8),
                  Text('Oxirgi fayl: $_backupPath',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
    );
  }
}
