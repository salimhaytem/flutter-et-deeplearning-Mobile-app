import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../models/rag_message.dart';
import '../services/rag_service.dart';
import '../services/voice_service.dart';

class RagProvider with ChangeNotifier {
  final RagService _ragService = RagService();
  final VoiceService _voiceService = VoiceService();
  
  // État
  File? _currentFile;
  final List<RagMessage> _messages = [];
  bool _isLoading = false;
  bool _isListening = false;
  
  // Paramètres
  double _temperature = 0.7;
  int _maxTokens = 500;
  
  // Getters
  File? get currentFile => _currentFile;
  List<RagMessage> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isListening => _isListening;
  double get temperature => _temperature;
  int get maxTokens => _maxTokens;

  // Setters paramètres
  void setTemperature(double value) {
    _temperature = value;
    notifyListeners();
  }

  void setMaxTokens(int value) {
    _maxTokens = value;
    notifyListeners();
  }

  // Actions
  Future<void> pickPdf() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result != null) {
        _isLoading = true;
        notifyListeners();

        File file = File(result.files.single.path!);
        await _ragService.processPdf(file);
        
        _currentFile = file;
        _messages.add(RagMessage(
          text: "Document '${result.files.single.name}' chargé et analysé. Posez vos questions !",
          isUser: false,
        ));
      }
    } catch (e) {
      _messages.add(RagMessage(
        text: "Erreur lors du chargement : $e",
        isUser: false,
      ));
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;
    if (_currentFile == null) {
      _messages.add(RagMessage(
        text: "Veuillez d'abord charger un document PDF.",
        isUser: false,
      ));
      notifyListeners();
      return;
    }

    // 1. Ajout message utilisateur
    _messages.add(RagMessage(text: text, isUser: true));
    _isLoading = true;
    notifyListeners();

    try {
      // 2. Appel Service
      final response = await _ragService.generateResponse(text);

      // 3. Ajout réponse bot
      _messages.add(RagMessage(text: response, isUser: false));
    } catch (e) {
      _messages.add(RagMessage(
        text: "Erreur de génération : $e",
        isUser: false,
      ));
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  void clearChat() {
    _messages.clear();
    notifyListeners();
  }

  // Voice Methods
  Future<void> startListening(Function(String) onText) async {
    _isListening = true;
    notifyListeners();
    await _voiceService.startListening((text) {
      onText(text);
    });
  }

  Future<void> stopListening() async {
    await _voiceService.stopListening();
    _isListening = false;
    notifyListeners();
  }

  Future<void> speak(String text) async {
    await _voiceService.speak(text);
  }

  Future<void> stopSpeaking() async {
    await _voiceService.stopSpeaking();
  }
}
