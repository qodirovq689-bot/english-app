import 'dart:io';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SpeechService {
  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();

  bool _ttsInitialized = false;
  bool? _sttAvailable;
  String _lastHeardWords = '';

  bool? get sttAvailable => _sttAvailable;
  String get lastHeardWords => _lastHeardWords;

  Future<bool> initTts() async {
    if (_ttsInitialized) return true;
    try {
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      _ttsInitialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> speakEnglish(String text, {double rate = 0.45}) async {
    try {
      final ok = await initTts();
      if (!ok) return false;
      await _tts.stop();
      await _tts.setSpeechRate(rate);
      await _tts.speak(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopTts() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<bool> checkSttCapability() async {
    if (_sttAvailable != null) return _sttAvailable!;
    try {
      _sttAvailable = await _stt.initialize();
    } catch (_) {
      _sttAvailable = false;
    }
    return _sttAvailable!;
  }

  Future<void> startListening({
    required void Function(String recognizedText) onResult,
  }) async {
    final available = await checkSttCapability();
    if (!available) return;
    _lastHeardWords = '';
    await _stt.listen(
      localeId: 'en_US',
      onResult: (result) {
        _lastHeardWords = result.recognizedWords;
        onResult(_lastHeardWords);
      },
    );
  }

  Future<void> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  /// Real token-overlap check only when actual STT recognized text exists.
  double? compareTranscript(String targetSentence, String recognizedText) {
    final cleanTarget = targetSentence
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9'\s]"), '')
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    final cleanSpoken = recognizedText
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9'\s]"), '')
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toSet();
    if (cleanTarget.isEmpty || cleanSpoken.isEmpty) return null;
    final matched = cleanTarget.where(cleanSpoken.contains).length;
    return (matched / cleanTarget.length) * 100.0;
  }
}
