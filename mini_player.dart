import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'audio_manager.dart';
import 'queue_page.dart';
import 'track.dart';
import 'main.dart'; // Pour navigatorKey et ArtistPage
import 'artist_page.dart';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});
  @override State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> with SingleTickerProviderStateMixin {
  final AudioManager _audio = AudioManager();
  late AnimationController _playPauseController;
  bool _isPlaying = false;
  bool _isLiked = false;
  Track? _currentTrack;

  @override
  void initState() {
    super.initState();
    _playPauseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));

    // Écoute de l'état (Play/Pause)
    _audio.playerStateStream.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state.playing;
          if (_isPlaying) _playPauseController.forward(); else _playPauseController.reverse();
        });
      }
    });

    // Écoute de la piste actuelle
    _audio.currentTrackStream.listen((track) {
      if (track != null && mounted) {
        setState(() { _currentTrack = track; });
        _checkIfLiked(track);
      }
    });
  }

  @override void dispose() { _playPauseController.dispose(); super.dispose(); }

  String _formatDuration(Duration? duration) {
    if (duration == null) return "--:--";
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String minutes = twoDigits(duration.inMinutes.remainder(60));
    String seconds = twoDigits(duration.inSeconds.remainder(60));
    return "${duration.inMinutes}:$seconds";
  }

  Future<void> _checkIfLiked(Track track) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final data = await Supabase.instance.client.from('favorites').select().eq('user_id', user.id).eq('track_id', track.id).maybeSingle();
      if (mounted) setState(() => _isLiked = data != null);
    } catch (e) {}
  }

  Future<void> _toggleLike() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _currentTrack == null) return;
    try {
      if (_isLiked) {
        await Supabase.instance.client.from('favorites').delete().match({'user_id': user.id, 'track_id': _currentTrack!.id});
        if (mounted) setState(() => _isLiked = false);
      } else {
        await Supabase.instance.client.from('favorites').insert({
          'user_id': user.id, 'track_id': _currentTrack!.id,
          'track_data': { 'id': _currentTrack!.id, 'title': _currentTrack!.title, 'performer': {'name': _currentTrack!.artist}, 'album': {'image': {'large': _currentTrack!.imageUrl}}, 'source': _currentTrack!.source, 'hires': _currentTrack!.isHiRes, 'type': 'track' }
        });
        if (mounted) setState(() => _isLiked = true);
      }
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_currentTrack == null) return const SizedBox.shrink();
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      margin: EdgeInsets.only(left: 10, right: 10, bottom: 10 + bottomPadding),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      decoration: BoxDecoration(
        color: const Color(0xFF14141E).withOpacity(0.98),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.8), blurRadius: 30, offset: const Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(borderRadius: BorderRadius.circular(8), child: CachedNetworkImage(imageUrl: _currentTrack!.imageUrl, width: 50, height: 50, fit: BoxFit.cover, errorWidget: (c, u, e) => const Icon(Icons.music_note, color: Colors.grey))),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_currentTrack!.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                    GestureDetector(
                      onTap: () {
                         navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => ArtistPage(artistName: _currentTrack!.artist, source: _currentTrack!.source)));
                      },
                      child: Text(_currentTrack!.artist, style: const TextStyle(fontSize: 12, color: Colors.grey, decoration: TextDecoration.underline), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              IconButton(icon: AnimatedSwitcher(duration: const Duration(milliseconds: 300), transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c), child: Icon(_isLiked ? FontAwesomeIcons.solidHeart : FontAwesomeIcons.heart, key: ValueKey(_isLiked), size: 18, color: _isLiked ? const Color(0xFFff0055) : Colors.white54)), onPressed: _toggleLike),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(icon: const Icon(Icons.queue_music, size: 20, color: Colors.white54), onPressed: () => togglePage(context, const QueuePage(), 'QueuePage')),
              IconButton(icon: const Icon(FontAwesomeIcons.backwardStep, size: 24, color: Colors.white), onPressed: () => _audio.seekToPrevious()),
              GestureDetector(
                onTap: () { if (_isPlaying) _audio.pause(); else _audio.play(); },
                child: Container(padding: const EdgeInsets.all(12), decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white), child: AnimatedIcon(icon: AnimatedIcons.play_pause, progress: _playPauseController, color: Colors.black, size: 30)),
              ),
              IconButton(icon: const Icon(FontAwesomeIcons.forwardStep, size: 24, color: Colors.white), onPressed: () => _audio.seekToNext()),
              IconButton(icon: const Icon(FontAwesomeIcons.microphoneLines, size: 18, color: Colors.white), onPressed: () => togglePage(context, LyricsPage(track: _currentTrack!), 'LyricsPage')),
            ],
          ),
          // SLIDER UNIFIÉ
          StreamBuilder<Duration>(
            stream: _audio.positionStream,
            builder: (context, snapshot) {
              final position = snapshot.data ?? Duration.zero;
              final total = _audio.duration; // Utilise le getter direct
              double progress = 0.0;
              if (total.inMilliseconds > 0) progress = (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
              return Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), overlayShape: SliderComponentShape.noOverlay, activeTrackColor: const Color(0xFF00d2ff), inactiveTrackColor: Colors.grey[800], thumbColor: Colors.white),
                    child: Slider(value: progress, onChanged: (value) { if (total.inMilliseconds > 0) _audio.seek(total * value); }),
                  ),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_formatDuration(position), style: const TextStyle(color: Colors.grey, fontSize: 10)), Text(_formatDuration(total), style: const TextStyle(color: Colors.grey, fontSize: 10))]))
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}