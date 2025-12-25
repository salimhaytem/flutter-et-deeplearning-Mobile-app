import 'dart:io';
import 'dart:math';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class RagService {
  // Simule une base de connaissance en mémoire
  List<String> _chunks = [];
  
  // Clé API Gemini (ATTENTION: À sécuriser en production)
  static const String _apiKey = "AIzaSyBeZcHzQzaOhifrK-MSSzYPMtA6LXapPyo";
  late final GenerativeModel _model;

  RagService() {
    _model = GenerativeModel(
      model: 'gemini-pro',
      apiKey: _apiKey,
    );
  }
  
  // Paramètres système
  String _systemPrompt = """
Tu es un assistant RAG intelligent.
Règles:
1. Réponds uniquement à partir du contexte fourni.
2. Si la réponse n'est pas dans le contexte, dis "Information non trouvée dans le document."
3. Sois clair et précis.
""";

  /// Extrait le texte d'un fichier PDF et le découpe en chunks
  Future<void> processPdf(File file) async {
    try {
      final List<int> bytes = await file.readAsBytes();
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      String text = PdfTextExtractor(document).extractText();
      document.dispose();

      // Nettoyage basique
      text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
      
      // Découpage en chunks
      _chunks = _chunkText(text, 1000, 100); // Augmenté pour Gemini
    } catch (e) {
      throw Exception("Erreur lors de la lecture du PDF: $e");
    }
  }

  List<String> _chunkText(String text, int size, int overlap) {
    List<String> chunks = [];
    for (int i = 0; i < text.length; i += (size - overlap)) {
      int end = (i + size < text.length) ? i + size : text.length;
      chunks.add(text.substring(i, end));
    }
    return chunks;
  }

  /// Trouve les chunks les plus pertinents pour une query
  List<String> _findRelevantChunks(String query, int maxChunks) {
    if (_chunks.isEmpty) return [];

    // NOTE: Idéalement, utiliser des embeddings ici aussi.
    // Pour l'instant, on garde la recherche par mot-clé simple
    // mais on augmente le contexte envoyé à Gemini.
    final queryWords = query.toLowerCase().split(' ');
    
    var scoredChunks = _chunks.map((chunk) {
      double score = 0;
      final chunkLower = chunk.toLowerCase();
      for (var word in queryWords) {
        if (word.length > 3 && chunkLower.contains(word)) {
          score += 1.0;
        }
      }
      return MapEntry(chunk, score);
    }).toList();

    scoredChunks.sort((a, b) => b.value.compareTo(a.value));

    // Si aucun mot clé trouvé, on prend les premiers chunks par défaut ou rien
    return scoredChunks
        .where((e) => e.value > 0)
        .take(maxChunks)
        .map((e) => e.key)
        .toList();
  }

  /// Génère une réponse via Gemini API
  Future<String> generateResponse(String query) async {
    // 1. Récupération du contexte
    final relevantChunks = _findRelevantChunks(query, 5); // Plus de contexte pour Gemini
    
    if (relevantChunks.isEmpty) {
      return "Information non trouvée dans le document. (Aucun contexte pertinent identifié)";
    }

    final context = relevantChunks.join("\n\n---\n\n");

    // 2. Construction du prompt
    final promptContent = [
      Content.text("""
$_systemPrompt

Contexte:
$context

Question: $query
""")
    ];

    try {
      // 3. Appel API Gemini
      final response = await _model.generateContent(promptContent);
      return response.text ?? "Pas de réponse générée.";
    } catch (e) {
      return "Erreur lors de l'appel à Gemini: $e";
    }
  }
}
