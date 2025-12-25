import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  late stt.SpeechToText _speech;
  late FlutterTts _flutterTts;
  bool _isListening = false;
  bool _isInitialized = false;

  bool get isListening => _isListening;

  VoiceService() {
    _speech = stt.SpeechToText();
    _flutterTts = FlutterTts();
    _initTts();
  }

  Future<void> _initTts() async {
    await _flutterTts.setLanguage("fr-FR"); // Default to French as interaction seems to be in French
    await _flutterTts.setPitch(1.0);
    await _flutterTts.setSpeechRate(0.5);
  }

  Future<bool> initSpeech() async {
    if (!_isInitialized) {
      bool available = await _speech.initialize(
        onStatus: (status) => print('onStatus: $status'),
        onError: (errorNotification) => print('onError: $errorNotification'),
      );
      _isInitialized = available;
      return available;
    }
    return true;
  }

  Future<void> startListening(Function(String) onResult) async {
    if (!_isInitialized) {
      await initSpeech();
    }
    
    if (_isInitialized) {
      _isListening = true;
      await _speech.listen(
        onResult: (val) => onResult(val.recognizedWords),
        localeId: "fr_FR",
      );
    }
  }

  Future<void> stopListening() async {
    _isListening = false;
    await _speech.stop();
  }

  Future<void> speak(String text) async {
    await _flutterTts.speak(text);
  }

  Future<void> stopSpeaking() async {
    await _flutterTts.stop();
  }
}
