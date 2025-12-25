import 'dart:math';
import 'package:flutter/material.dart';
import '../services/stock_service.dart';

class StockPage extends StatefulWidget {
  const StockPage({super.key});

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  final StockService _stockService = StockService();
  final List<TextEditingController> _controllers = [];
  double? _prediction;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Initialize 10 controllers
    for (int i = 0; i < 10; i++) {
      _controllers.add(TextEditingController());
    }
    _generateRandomData();
  }

  void _generateRandomData() {
    final random = Random();
    // Generate a simple sine wave like pattern + noise
    double start = random.nextDouble() * 10;
    for (int i = 0; i < 10; i++) {
        double val = sin(start + i * 0.5) + random.nextDouble() * 0.1;
        _controllers[i].text = val.toStringAsFixed(4);
    }
  }

  Future<void> _predict() async {
    setState(() {
      _isLoading = true;
      _prediction = null;
    });

    try {
      List<double> input = _controllers
          .map((c) => double.tryParse(c.text.replaceAll(',', '.')) ?? 0.0)
          .toList();

      final result = await _stockService.predict(input);
      
      setState(() {
        _prediction = result;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _stockService.close();
    for (var c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prédiction Bourse (LSTM)'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Entrez les 10 dernières valeurs (ou générez-les)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(10, (index) {
                return SizedBox(
                  width: (MediaQuery.of(context).size.width - 48) / 2, // 2 columns
                  child: TextField(
                    controller: _controllers[index],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'T-${10 - index}',
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _generateRandomData,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Générer Aléatoire'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _predict,
                    icon: const Icon(Icons.analytics),
                    label: const Text('Prédire'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_prediction != null)
              Card(
                color: Colors.indigo.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      const Text('Valeur Prédite (T+1)', style: TextStyle(fontSize: 18, color: Colors.indigo)),
                      const SizedBox(height: 10),
                      Text(
                        _prediction!.toStringAsFixed(4),
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
