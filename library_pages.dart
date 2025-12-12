import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'track.dart';
import 'main.dart'; // Pour FadeInSlide
import 'badges.dart'; // IMPORT DES BADGES

// --- VUE FAVORIS ---
class FavoritesView extends StatelessWidget {
  final Function(Track) onPlay;
  final String? currentTrackId;

  const FavoritesView({super.key, required this.onPlay, required this.currentTrackId});

  @override
  Widget build(BuildContext context) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    const primaryColor = Color(0xFF00d2ff);

    if (userId == null) return const Center(child: Text("Connectez-vous", style: TextStyle(color: Colors.white)));

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('favorites')
          .stream(primaryKey: ['id'])
          .eq('user_id', userId)
          .order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return Center(child: CircularProgressIndicator(color: primaryColor));
        final data = snapshot.data!;
        if (data.isEmpty) return const Center(child: Text("Aucun favori", style: TextStyle(color: Colors.grey)));

        return GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, childAspectRatio: 0.75, crossAxisSpacing: 15, mainAxisSpacing: 15,
          ),
          itemCount: data.length,
          itemBuilder: (context, index) {
            final trackData = data[index]['track_data'];
            if (trackData == null) return const SizedBox();
            final track = Track.fromJson(trackData);
            final isActive = currentTrackId == track.id;

            return FadeInSlide(
              delay: index * 30,
              child: GestureDetector(
                onTap: () => onPlay(track),
                child: Container(
                  decoration: BoxDecoration(
                    color: isActive ? primaryColor.withOpacity(0.2) : Colors.black.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: isActive ? primaryColor : Colors.white.withOpacity(0.1)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack( // AJOUT DU STACK POUR LES BADGES
                          children: [
                            Container(
                              width: double.infinity, margin: const EdgeInsets.all(10),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl: track.imageUrl, fit: BoxFit.cover,
                                  errorWidget: (context, url, error) => const Icon(Icons.music_note),
                                ),
                              ),
                            ),
                            
                            // BADGES
                            Positioned(
                              top: 18, right: 18, // 10 (margin) + 8 (padding)
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: buildTrackBadges(track),
                              ),
                            ),

                            // BOUTON DELETE (Conserbation de la fonctionnalité existante)
                            Positioned(
                              top: 15, left: 15, // Changé à gauche pour ne pas gêner les badges
                              child: GestureDetector(
                                onTap: () async {
                                  await Supabase.instance.client.from('favorites').delete().eq('id', data[index]['id']);
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), shape: BoxShape.circle),
                                  child: const Icon(Icons.delete_outline, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 4),
                            Text(track.artist, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// --- VUE HISTORIQUE ---
class HistoryView extends StatefulWidget {
  final Function(Track) onPlay;
  final String? currentTrackId;

  const HistoryView({super.key, required this.onPlay, required this.currentTrackId});

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  late Future<List<Map<String, dynamic>>> _historyFuture;

  @override
  void initState() {
    super.initState();
    if (userId != null) _loadHistory();
  }

  void _loadHistory() {
    _historyFuture = Supabase.instance.client
        .from('history')
        .select()
        .eq('user_id', userId!)
        .order('played_at', ascending: false)
        .limit(50);
  }

  Future<void> _refresh() async {
    setState(() { _loadHistory(); });
    await _historyFuture;
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00d2ff);
    if (userId == null) return const Center(child: Text("Connectez-vous", style: TextStyle(color: Colors.white)));

    return RefreshIndicator(
      onRefresh: _refresh,
      color: primaryColor,
      backgroundColor: const Color(0xFF14141E),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return Center(child: CircularProgressIndicator(color: primaryColor));
          final data = snapshot.data ?? [];
          if (data.isEmpty) return ListView(children: const [SizedBox(height: 300), Center(child: Text("Historique vide", style: TextStyle(color: Colors.grey)))]);

          return GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, childAspectRatio: 0.75, crossAxisSpacing: 15, mainAxisSpacing: 15,
            ),
            itemCount: data.length,
            itemBuilder: (context, index) {
              final trackData = data[index]['track_data'];
              if (trackData == null) return const SizedBox();
              final track = Track.fromJson(trackData);
              final isActive = widget.currentTrackId == track.id;

              return FadeInSlide(
                delay: index * 30,
                child: GestureDetector(
                  onTap: () => widget.onPlay(track),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isActive ? primaryColor.withOpacity(0.2) : Colors.black.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isActive ? primaryColor : Colors.white.withOpacity(0.1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack( // AJOUT DU STACK POUR LES BADGES
                            children: [
                              Container(
                                width: double.infinity, margin: const EdgeInsets.all(10),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: CachedNetworkImage(
                                    imageUrl: track.imageUrl, fit: BoxFit.cover,
                                    errorWidget: (context, url, error) => const Icon(Icons.music_note),
                                  ),
                                ),
                              ),
                              
                              // BADGES
                              Positioned(
                                top: 18, right: 18,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: buildTrackBadges(track),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(track.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 4),
                              Text(track.artist, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}