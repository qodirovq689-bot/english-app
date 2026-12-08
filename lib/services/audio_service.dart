import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

class AudioPlaybackState {
  final String? activeAssetPath;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration duration;
  final double speed;
  final String? errorMessage;

  const AudioPlaybackState({
    this.activeAssetPath,
    this.isPlaying = false,
    this.isLoading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.errorMessage,
  });
}

class OfflineAudioService {
  final AudioPlayer _player = AudioPlayer();
  String? _currentAsset;

  AudioPlayer get player => _player;
  String? get currentAsset => _currentAsset;

  Future<bool> assetExists(String assetPath) async {
    try {
      await rootBundle.load(assetPath);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> playAsset(String assetPath, {double speed = 1.0}) async {
    try {
      final exists = await assetExists(assetPath);
      if (!exists) {
        return 'Audio fayl topilmadi: $assetPath';
      }
      if (_currentAsset != assetPath) {
        await _player.setAsset(assetPath);
        _currentAsset = assetPath;
      }
      await _player.setSpeed(speed);
      await _player.play();
      return null;
    } catch (e) {
      return 'Audioni ijro etishda xatolik: $e';
    }
  }

  Future<void> pause() => _player.pause();

  Future<void> replay() async {
    await _player.seek(Duration.zero);
    await _player.play();
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  Future<void> stop() async {
    await _player.stop();
    _currentAsset = null;
  }

  Future<void> dispose() => _player.dispose();
}
