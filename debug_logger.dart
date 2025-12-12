import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DebugLogger {
  // Liste observable des logs (accessibles partout)
  static final ValueNotifier<List<String>> logsNotifier = ValueNotifier([]);

  // Fonction pour ajouter un log
  static void log(String message) {
    final now = DateTime.now();
    final time = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
    final entry = "[$time] $message";
    
    // On l'affiche aussi dans la console classique
    print(entry);

    // On met à jour l'interface
    final current = logsNotifier.value;
    // On garde seulement les 200 dernières lignes pour la mémoire
    if (current.length > 200) {
      List<String> truncated = List.from(current)..removeAt(0);
      logsNotifier.value = [...truncated, entry];
    } else {
      logsNotifier.value = [...current, entry];
    }
  }
}

class DebugLogPage extends StatelessWidget {
  const DebugLogPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Console Debug", style: TextStyle(color: Colors.white, fontSize: 16)),
        backgroundColor: Colors.grey[900],
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: () {
              final text = DebugLogger.logsNotifier.value.join('\n');
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Logs copiés !")));
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => DebugLogger.logsNotifier.value = [],
          ),
        ],
      ),
      body: ValueListenableBuilder<List<String>>(
        valueListenable: DebugLogger.logsNotifier,
        builder: (context, logs, _) {
          if (logs.isEmpty) {
            return const Center(child: Text("Aucun log disponible", style: TextStyle(color: Colors.grey)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(10),
            // Inversion : Le plus récent en HAUT
            itemCount: logs.length,
            itemBuilder: (context, index) {
              final entry = logs[logs.length - 1 - index];
              
              Color color = Colors.white;
              if (entry.contains("[ERREUR]")) color = Colors.redAccent;
              else if (entry.contains("[FADE]")) color = Colors.cyanAccent;
              else if (entry.contains("[LOAD]")) color = Colors.amberAccent;
              else if (entry.contains("[ACTION]")) color = Colors.greenAccent;

              return Container(
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.1)))
                ),
                child: Text(
                  entry, 
                  style: TextStyle(color: color, fontFamily: 'monospace', fontSize: 11),
                ),
              );
            },
          );
        },
      ),
    );
  }
}