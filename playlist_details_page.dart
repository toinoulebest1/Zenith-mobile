import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'track.dart';
import 'audio_manager.dart';
import 'badges.dart'; // Assurez-vous d'avoir ce fichier

class PlaylistDetailsPage extends StatefulWidget {
  final Track playlist;
  const PlaylistDetailsPage({super.key, required this.playlist});

  @override
  State<PlaylistDetailsPage> createState() => _PlaylistDetailsPageState();
}

class _PlaylistDetailsPageState extends State<PlaylistDetailsPage> {
  final AudioManager _audio = AudioManager(); // Singleton
  List<Track> _tracks = [];
  bool _isLoading = true;
  String? _currentTrackId;
  String? _currentTrackImage;

  @override
  void initState() {
    super.initState();
    _loadTracks();

    // Écouteur mis à jour pour le système double lecteur
    _audio.currentTrackStream.listen((track) {
      if (track != null && mounted) {
        setState(() {
          _currentTrackId = track.id;
          if (track.imageUrl.isNotEmpty) {
             _currentTrackImage = track.imageUrl;
          }
        });
      }
    });
  }

  Future<void> _loadTracks() async {
    // On passe la source (deezer, yt_lazy...) pour récupérer les bons détails
    final tracks = await _audio.api.getPlaylistDetails(widget.playlist.id, source: widget.playlist.source);
    if (mounted) {
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00d2ff);

    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      body: Stack(
        children: [
          // FOND FLOUTÉ
          if (_currentTrackImage != null)
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 800),
                child: Container(
                  key: ValueKey(_currentTrackImage),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
                    child: CachedNetworkImage(
                      imageUrl: _currentTrackImage!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      color: Colors.black.withOpacity(0.6),
                      colorBlendMode: BlendMode.darken,
                      errorWidget: (context, url, error) => Container(color: Colors.black),
                    ),
                  ),
                ),
              ),
            ),

          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 320.0,
                floating: false,
                pinned: true,
                backgroundColor: const Color(0xFF14141E).withOpacity(0.8),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                  title: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        widget.playlist.title,
                        style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        "Par ${widget.playlist.artist}",
                        style: GoogleFonts.outfit(color: primaryColor, fontSize: 10, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedNetworkImage(imageUrl: widget.playlist.imageUrl, fit: BoxFit.cover),
                      Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withOpacity(0.9)]))),
                    ],
                  ),
                ),
              ),

              if (_isLoading)
                const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: primaryColor)))
              else if (_tracks.isEmpty)
                const SliverFillRemaining(child: Center(child: Text("Playlist vide", style: TextStyle(color: Colors.white))))
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(15, 20, 15, 140),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 0.75, crossAxisSpacing: 15, mainAxisSpacing: 15),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final track = _tracks[index];
                        final isActive = _currentTrackId == track.id;

                        return GestureDetector(
                          onTap: () => _audio.playPlaylistList(_tracks, index),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isActive ? primaryColor.withOpacity(0.2) : Colors.black.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isActive ? primaryColor : Colors.white.withOpacity(0.1), width: isActive ? 2 : 1),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Container(
                                        width: double.infinity, margin: const EdgeInsets.all(10),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(12),
                                          child: CachedNetworkImage(imageUrl: track.imageUrl, fit: BoxFit.cover, errorWidget: (context, url, error) => const Icon(Icons.music_note, color: Colors.grey)),
                                        ),
                                      ),
                                      // BADGES
                                      Positioned(
                                        top: 18, right: 18,
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: buildTrackBadges(track)),
                                      ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(track.title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isActive ? primaryColor : Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 4),
                                      Text(track.artist, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: _tracks.length,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}