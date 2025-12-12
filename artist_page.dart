import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'api_service.dart';
import 'track.dart';
import 'audio_manager.dart';
import 'main.dart'; // Pour FadeInSlide et navigatorKey
import 'badges.dart';
import 'playlist_details_page.dart'; // Si on clique sur un album

class ArtistPage extends StatefulWidget {
  final String artistName;
  final String? artistId;
  final String? source;

  const ArtistPage({super.key, required this.artistName, this.artistId, this.source});

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  final AudioManager _audio = AudioManager();
  final ApiService _api = ApiService();
  
  bool _isLoading = true;
  Map<String, dynamic>? _artistData;
  List<Track> _topTracks = [];
  List<Track> _albums = [];
  bool _isBioExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final data = await _api.getArtistBio(widget.artistName, id: widget.artistId, source: widget.source);
    
    if (mounted) {
      setState(() {
        _artistData = data;
        
        // Parsing Top Tracks
        if (data['top_tracks'] != null) {
          for (var t in data['top_tracks']) {
            _topTracks.add(Track.fromJson(t));
          }
        }

        // Parsing Albums (On force le type 'album' pour avoir le bon badge)
        if (data['albums'] != null) {
          for (var a in data['albums']) {
            var albumData = Map<String, dynamic>.from(a);
            albumData['type'] = 'album'; 
            // Si l'artiste n'est pas précisé dans l'album, on met l'artiste courant
            if (albumData['artist'] == null) {
               albumData['artist'] = {'name': widget.artistName};
            }
            _albums.add(Track.fromJson(albumData));
          }
        }
        
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00d2ff);
    String artistImage = _artistData?['image'] ?? "https://placehold.co/400x400/1a1a1a/666666?text=${widget.artistName[0]}";
    String bio = _artistData?['bio'] ?? "";

    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: primaryColor))
        : CustomScrollView(
            slivers: [
              // --- HEADER ARTISTE ---
              SliverAppBar(
                expandedHeight: 380.0,
                pinned: true,
                backgroundColor: const Color(0xFF14141E),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Fond flouté
                      ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
                        child: CachedNetworkImage(
                          imageUrl: artistImage, 
                          fit: BoxFit.cover,
                          color: Colors.black.withOpacity(0.5),
                          colorBlendMode: BlendMode.darken,
                        ),
                      ),
                      // Contenu Header
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 40),
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 30, spreadRadius: 5)],
                                border: Border.all(color: Colors.white.withOpacity(0.1), width: 4)
                              ),
                              child: ClipOval(
                                child: CachedNetworkImage(
                                  imageUrl: artistImage,
                                  width: 180, height: 180, fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 15),
                            Text(
                              _artistData?['name'] ?? widget.artistName,
                              style: GoogleFonts.outfit(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                            // Bio
                            if (bio.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                                child: GestureDetector(
                                  onTap: () => setState(() => _isBioExpanded = !_isBioExpanded),
                                  child: Column(
                                    children: [
                                      Text(
                                        bio,
                                        style: const TextStyle(color: Colors.grey, fontSize: 13, height: 1.4),
                                        maxLines: _isBioExpanded ? 100 : 3,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                      ),
                                      if (!_isBioExpanded && bio.length > 100)
                                        Text("Lire la suite", style: TextStyle(color: primaryColor, fontSize: 12, fontWeight: FontWeight.bold))
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // --- TOP TITRES ---
              if (_topTracks.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 30, 20, 15),
                    child: Row(
                      children: [
                        const Icon(Icons.star, color: primaryColor, size: 20),
                        const SizedBox(width: 10),
                        Text("Top Titres", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final track = _topTracks[index];
                      return ListTile(
                        leading: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: CachedNetworkImage(imageUrl: track.imageUrl, width: 50, height: 50, fit: BoxFit.cover),
                            ),
                            // Petit badge de rang
                            Positioned(
                              top: 0, left: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                color: Colors.black54,
                                child: Text("#${index + 1}", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                            )
                          ],
                        ),
                        title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        subtitle: Text(track.artist, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                        trailing: track.isHiRes ? const Icon(Icons.high_quality, color: primaryColor, size: 16) : null,
                        onTap: () => _audio.playTrack(track),
                      );
                    },
                    childCount: _topTracks.length,
                  ),
                ),
              ],

              // --- ALBUMS ---
              if (_albums.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 40, 20, 15),
                    child: Row(
                      children: [
                        const Icon(Icons.album, color: primaryColor, size: 20),
                        const SizedBox(width: 10),
                        Text("Albums", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(15, 0, 15, 50),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.75,
                      crossAxisSpacing: 15,
                      mainAxisSpacing: 15,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final album = _albums[index];
                        return GestureDetector(
                          onTap: () {
                            // Ouvrir la page de détails de l'album (on utilise PlaylistDetailsPage pour l'instant car compatible)
                            Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistDetailsPage(playlist: album)));
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withOpacity(0.1)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.all(10),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(12),
                                          child: CachedNetworkImage(
                                            imageUrl: album.imageUrl,
                                            fit: BoxFit.cover,
                                            errorWidget: (context, url, error) => const Icon(Icons.album, color: Colors.grey),
                                          ),
                                        ),
                                      ),
                                      // LES BADGES SUR L'ALBUM (Exactement comme demandé)
                                      Positioned(
                                        top: 18, right: 18,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: buildTrackBadges(album), // Appel à badges.dart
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
                                      Text(
                                        album.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        album.artist, // Année ou artiste
                                        style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: _albums.length,
                    ),
                  ),
                ),
              ],
            ],
          ),
    );
  }
}