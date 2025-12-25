import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/rag_provider.dart';
import '../models/rag_message.dart';

class RagChatPage extends StatelessWidget {
  const RagChatPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ragProvider = Provider.of<RagProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('RAG Chatbot'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: ragProvider.clearChat,
            tooltip: 'Effacer le chat',
          ),
        ],
      ),
      body: Column(
        children: [
          // Section Configuration (Repliable ou fixe en haut)
          _buildConfigSection(context, ragProvider),
          
          // Section Chat
          Expanded(
            child: ragProvider.messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: ragProvider.messages.length,
                    itemBuilder: (context, index) {
                      final msg = ragProvider.messages[index];
                      return _buildMessageBubble(msg, ragProvider);
                    },
                  ),
          ),
          
          // Indicateur de chargement
          if (ragProvider.isLoading)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: LinearProgressIndicator(color: Colors.teal),
            ),
            
          // Zone de saisie
          _buildInputSection(context, ragProvider),
        ],
      ),
    );
  }

  Widget _buildConfigSection(BuildContext context, RagProvider provider) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.teal.shade50,
      child: Column(
        children: [
          // Bouton Upload
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: provider.isLoading ? null : provider.pickPdf,
                  icon: const Icon(Icons.upload_file),
                  label: Text(provider.currentFile == null 
                      ? "Charger un PDF" 
                      : "PDF: ${provider.currentFile!.path.split(Platform.pathSeparator).last}"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          
          // Sliders Paramètres
          Row(
            children: [
              const Text("Temp: ", style: TextStyle(fontWeight: FontWeight.bold)),
              Expanded(
                child: Slider(
                  value: provider.temperature,
                  min: 0.0,
                  max: 1.0,
                  divisions: 10,
                  label: provider.temperature.toString(),
                  activeColor: Colors.teal,
                  onChanged: provider.setTemperature,
                ),
              ),
              Text(provider.temperature.toString()),
            ],
          ),
          Row(
            children: [
              const Text("Max Tokens: ", style: TextStyle(fontWeight: FontWeight.bold)),
              Expanded(
                child: Slider(
                  value: provider.maxTokens.toDouble(),
                  min: 100,
                  max: 2000,
                  divisions: 19,
                  label: provider.maxTokens.toString(),
                  activeColor: Colors.teal,
                  onChanged: (v) => provider.setMaxTokens(v.toInt()),
                ),
              ),
              Text(provider.maxTokens.toString()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            "Importez un PDF pour commencer à discuter !",
            style: TextStyle(color: Colors.grey[500], fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(RagMessage message, RagProvider provider) {
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: const BoxConstraints(maxWidth: 300),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!message.isUser)
              IconButton(
                icon: const Icon(Icons.volume_up, size: 20, color: Colors.grey),
                onPressed: () => provider.speak(message.text),
              ),
            Flexible(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: message.isUser ? Colors.teal : Colors.grey[200],
                  borderRadius: BorderRadius.circular(16).copyWith(
                    bottomRight: message.isUser ? Radius.zero : null,
                    bottomLeft: !message.isUser ? Radius.zero : null,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.text,
                      style: TextStyle(
                        color: message.isUser ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${message.timestamp.hour}:${message.timestamp.minute.toString().padLeft(2, '0')}",
                      style: TextStyle(
                        fontSize: 10,
                        color: message.isUser ? Colors.teal[100] : Colors.grey[600],
                      ),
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

  Widget _buildInputSection(BuildContext context, RagProvider provider) {
    final TextEditingController _controller = TextEditingController();

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, -2),
            blurRadius: 5,
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              provider.isListening ? Icons.mic : Icons.mic_none,
              color: provider.isListening ? Colors.red : Colors.grey,
            ),
            onPressed: () {
              if (provider.isListening) {
                provider.stopListening();
              } else {
                provider.startListening((text) {
                  _controller.text = text;
                  // Move cursor to end
                  _controller.selection = TextSelection.fromPosition(
                    TextPosition(offset: _controller.text.length),
                  );
                });
              }
            },
          ),
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: "Posez votre question...",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              textInputAction: TextInputAction.send,
              onSubmitted: (value) {
                provider.sendMessage(value);
                _controller.clear();
              },
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: Colors.teal,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: () {
                provider.sendMessage(_controller.text);
                _controller.clear();
              },
            ),
          ),
        ],
      ),
    );
  }
}
