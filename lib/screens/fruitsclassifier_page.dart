import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class FruitsclassifierPage extends StatefulWidget {
  const FruitsclassifierPage({super.key});

  @override
  State<FruitsclassifierPage> createState() => _FruitsclassifierPageState();
}

class _FruitsclassifierPageState extends State<FruitsclassifierPage> {
  final ImagePicker _picker = ImagePicker();
  Interpreter? _interpreter;
  List<String> _labels = [];

  File? _imageFile;
  String? _resultLabel;
  Map<String, double>? _allProbabilities;
  bool _busy = false; // Used as _isLoading
  bool _isModelLoading = true;
  String? _errorMessage;
  int? _inferenceTimeMs;

  // Ton modèle est entraîné en 32x32
  static const int _inputSize = 32;

  @override
  void initState() {
    super.initState();
    _loadModelAndLabels();
  }

  Future<void> _loadModelAndLabels() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/model/model.tflite');
      final labelsStr = await rootBundle.loadString('assets/model/labels.txt');
      _labels = labelsStr
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      setState(() {
        _isModelLoading = false;
      });
    } catch (e) {
      debugPrint("Erreur chargement modèle/labels: $e");
      setState(() {
        _isModelLoading = false;
        _errorMessage = 'Erreur lors du chargement du modèle: $e';
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
          _resultLabel = null;
          _allProbabilities = null;
          _errorMessage = null;
        });
        // Optional: Auto predict? No, user wants button.
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur lors de la sélection: $e';
      });
    }
  }

  List<double> _softmax(List<double> logits) {
    if (logits.isEmpty) return [];
    final maxLogit = logits.reduce(max);
    final exps = logits.map((x) => exp(x - maxLogit)).toList();
    final sumExp = exps.reduce((a, b) => a + b);
    return exps.map((e) => e / sumExp).toList();
  }

  Future<void> _predict() async {
    if (_imageFile == null) return;
    if (_interpreter == null || _labels.isEmpty) {
      setState(() => _errorMessage = "Modèle non chargé");
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    final stopwatch = Stopwatch()..start();

    try {
      // 1) decode image
      final bytes = await _imageFile!.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception("Image invalide");

      // 2) resize 32x32
      final resized = img.copyResize(
        decoded,
        width: _inputSize,
        height: _inputSize,
        interpolation: img.Interpolation.linear,
      );

      // 3) construire l’input float32
      // ⚠️ PAS de /255 ici car ton modèle contient Rescaling(1./255)
      final input = Float32List(_inputSize * _inputSize * 3);
      int idx = 0;

      for (int y = 0; y < _inputSize; y++) {
        for (int x = 0; x < _inputSize; x++) {
          final p = resized.getPixel(x, y);
          input[idx++] = p.r.toDouble();
          input[idx++] = p.g.toDouble();
          input[idx++] = p.b.toDouble();
        }
      }

      // reshape en [1, 32, 32, 3]
      final inputTensor = input.reshape([1, _inputSize, _inputSize, 3]);

      // 4) output [1, N]
      final output = List.generate(1, (_) => List.filled(_labels.length, 0.0));

      // 5) inference
      _interpreter!.run(inputTensor, output);

      // 6) logits -> softmax -> best
      final logits = output[0].map((e) => e.toDouble()).toList();
      final probs = _softmax(logits);

      int bestIdx = 0;
      double bestProb = probs[0];
      final Map<String, double> allProbs = {};

      for (int i = 0; i < probs.length; i++) {
        // Safe check for index
        if (i < _labels.length) {
          allProbs[_labels[i]] = probs[i];
          if (probs[i] > bestProb) {
            bestProb = probs[i];
            bestIdx = i;
          }
        }
      }

      stopwatch.stop();

      setState(() {
        _resultLabel = _labels[bestIdx];
        _allProbabilities = Map.fromEntries(
            allProbs.entries.toList()..sort((a, b) => b.value.compareTo(a.value))
        );
        _inferenceTimeMs = stopwatch.elapsedMilliseconds;
        _busy = false;
      });
    } catch (e) {
      debugPrint("Erreur predict: $e");
      setState(() {
        _errorMessage = "Erreur de classification: $e";
        _busy = false;
      });
    }
  }

  @override
  void dispose() {
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Classification IA'),
        centerTitle: true,
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isModelLoading
          ? _buildLoadingModel()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Zone d'image
                  _buildImageSection(),
                  const SizedBox(height: 20),

                  // Boutons de sélection
                  _buildSelectionButtons(),
                  const SizedBox(height: 20),

                  // Bouton de classification
                  _buildClassifyButton(),
                  const SizedBox(height: 20),

                  // Résultats
                  if (_resultLabel != null) _buildResultSection(),

                  // Erreur
                  if (_errorMessage != null) _buildErrorSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildLoadingModel() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Colors.teal),
          SizedBox(height: 20),
          Text(
            'Chargement du modèle IA...',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return Container(
      height: 280,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: _imageFile != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(
                _imageFile!,
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 80,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 12),
                Text(
                  'Sélectionnez une image',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[500],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSelectionButtons() {
    return Row(
      children: [
        Expanded(
          child: _buildActionButton(
            icon: Icons.photo_library,
            label: 'Galerie',
            onPressed: () => _pickImage(ImageSource.gallery),
            color: Colors.teal,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildActionButton(
            icon: Icons.camera_alt,
            label: 'Caméra',
            onPressed: () => _pickImage(ImageSource.camera),
            color: Colors.teal.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required Color color,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
      ),
    );
  }

  Widget _buildClassifyButton() {
    final bool canClassify = _imageFile != null && !_busy;

    return ElevatedButton(
      onPressed: canClassify ? _predict : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 3,
        disabledBackgroundColor: Colors.grey[300],
      ),
      child: _busy
          ? const SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome, size: 24),
                SizedBox(width: 8),
                Text(
                  'Analyser l\'image',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
    );
  }

  Widget _buildResultSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.teal.shade50, Colors.teal.shade100],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.teal.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Résultat principal
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.teal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Résultat',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    Text(
                      _resultLabel ?? 'Inconnu',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),

          // Probabilités
          if (_allProbabilities != null)
            ..._allProbabilities!.entries.map((entry) {
              final isSelected = entry.key == _resultLabel;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: isSelected ? Colors.teal : Colors.black87,
                          ),
                        ),
                        Text(
                          '${(entry.value * 100).toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.teal : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: entry.value,
                        backgroundColor: Colors.grey[300],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isSelected ? Colors.teal : Colors.grey,
                        ),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              );
            }),

          const Divider(),
          const SizedBox(height: 8),

          // Temps d'inférence
          if (_inferenceTimeMs != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.timer_outlined, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  'Temps d\'inférence: ${_inferenceTimeMs}ms',
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildErrorSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _errorMessage ?? 'Erreur inconnue',
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        ],
      ),
    );
  }
}
