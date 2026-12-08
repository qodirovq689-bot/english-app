import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/database_helper.dart';
import '../data/learning_repository.dart';
import '../models/level_model.dart';
import '../models/user_profile_model.dart';
import '../services/ai_tutor_service.dart';
import '../services/audio_service.dart';
import '../services/speech_service.dart';

final databaseHelperProvider = Provider<DatabaseHelper>((ref) {
  final helper = DatabaseHelper();
  ref.onDispose(() => helper.close());
  return helper;
});

final repositoryProvider = Provider<LearningRepository>((ref) {
  return LearningRepository(ref.watch(databaseHelperProvider));
});

final audioServiceProvider = Provider<OfflineAudioService>((ref) {
  final service = OfflineAudioService();
  ref.onDispose(() => service.dispose());
  return service;
});

final speechServiceProvider = Provider<SpeechService>((ref) {
  return SpeechService();
});

final aiTutorServiceProvider = Provider<AiTutorService>((ref) {
  return AiTutorService();
});

final dashboardSummaryProvider =
    FutureProvider<DashboardSummary>((ref) async {
  return ref.watch(repositoryProvider).getDashboardSummary();
});

final levelsProvider = FutureProvider<List<CefrLevel>>((ref) async {
  return ref.watch(repositoryProvider).getLevels();
});

final userProfileProvider = FutureProvider<UserProfile>((ref) async {
  return ref.watch(repositoryProvider).getProfile();
});

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
final selectedTabProvider = StateProvider<int>((ref) => 0);
