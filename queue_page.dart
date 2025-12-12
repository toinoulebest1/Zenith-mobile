import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'audio_manager.dart';
import 'track.dart';

class QueuePage extends StatefulWidget {
  const QueuePage({super.key}); // Plus de paramètres requis

  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState extends State<QueuePage> {
  final AudioManager _audio = AudioManager(); // Singleton

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00d2ff);

    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      appBar: AppBar(
        backgroundColor: const Color(0xFF14141E),
        elevation: 0,
        centerTitle: true,
        title: Text(
          "File d'attente",
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<List<Track>>(
        stream: _audio.queueStream,
        initialData: _audio.queue,
        builder: (context, snapshot) {
          final queue = snapshot.data ?? [];

          if (queue.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.queue_music, size: 60, color: Colors.grey),
                  const SizedBox(height: 20),
                  Text("La file d'attente est vide", style: GoogleFonts.outfit(color: Colors.grey, fontSize: 18)),
                ],
              ),
            );
          }

          return StreamBuilder<Track?>(
            stream: _audio.currentTrackStream,
            initialData: _audio.currentTrack,
            builder: (context, trackSnapshot) {
              final currentTrack = trackSnapshot.data;

              return ReorderableListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: queue.length,
                buildDefaultDragHandles: false,
                onReorder: (int oldIndex, int newIndex) {
                  _audio.reorderQueue(oldIndex, newIndex);
                },
                itemBuilder: (context, index) {
                  final track = queue[index];
                  // On compare les ID ou les objets pour savoir si c'est la piste en cours
                  final isPlaying = (currentTrack != null && track == currentTrack); 

                  return Dismissible(
                    key: ValueKey("${track.id}_$index"),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(color: Colors.red.withOpacity(0.8), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (direction) {
                      _audio.removeFromQueue(index);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("${track.title} retiré"), duration: const Duration(milliseconds: 800), backgroundColor: const Color(0xFF14141E)),
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isPlaying ? primaryColor.withOpacity(0.1) : Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: isPlaying ? Border.all(color: primaryColor.withOpacity(0.3)) : null,
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(10, 5, 5, 5),
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 25,
                              child: Center(
                                child: isPlaying 
                                  ? Icon(Icons.equalizer, color: primaryColor, size: 20)
                                  : Text("${index + 1}", style: const TextStyle(color: Colors.grey, fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: CachedNetworkImage(
                                imageUrl: track.imageUrl,
                                width: 45, height: 45, fit: BoxFit.cover,
                                errorWidget: (context, url, error) => const Icon(Icons.music_note, color: Colors.grey),
                              ),
                            ),
                          ],
                        ),
                        title: Text(
                          track.title,
                          style: TextStyle(color: isPlaying ? primaryColor : Colors.white, fontWeight: isPlaying ? FontWeight.bold : FontWeight.w500, fontSize: 14),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          track.artist,
                          style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                        ),
                        trailing: ReorderableDragStartListener(
                          index: index,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            color: Colors.transparent,
                            child: const Icon(Icons.drag_handle, color: Colors.grey),
                          ),
                        ),
                        onTap: () {
                          _audio.seekToIndex(index);
                        },
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}