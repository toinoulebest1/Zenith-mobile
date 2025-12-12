import 'dart:async';
import 'dart:io'; // Nécessaire pour Platform.isAndroid
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:equalizer_flutter/equalizer_flutter.dart';
import 'api_service.dart';
import 'track.dart';
import 'debug_logger.dart';

class AudioManager {
  static final AudioManager _instance = AudioManager._internal();
  factory AudioManager() => _instance;
  AudioManager._internal();

  late AudioPlayer _player;
  
  final ApiService api = ApiService();
  final List<Track> _queue = [];
  int _currentIndex = -1;
  
  double crossfadeDuration = 0.0;
  bool _isEqualizerEnabled = false;
  final Map<int, double> eqGains = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0};

  final _playerStateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration>.broadcast();
  final _currentTrackController = StreamController<Track?>.broadcast();
  final _queueController = StreamController<List<Track>>.broadcast();

  Stream<PlayerState> get playerStateStream => _playerStateController.stream;
  Stream<Duration> get positionStream => _positionController.stream;
  Stream<Duration> get durationStream => _durationController.stream;
  Stream<Track?> get currentTrackStream => _currentTrackController.stream;
  Stream<List<Track>> get queueStream => _queueController.stream;
  
  List<Track> get queue => List.unmodifiable(_queue);
  Track? get currentTrack => (_currentIndex >= 0 && _currentIndex < _queue.length) ? _queue[_currentIndex] : null;
  bool get isPlaying => _player.playing;
  Duration get duration => _player.duration ?? Duration.zero;
  Duration get position => _player.position;

  Future<void> init() async {
    DebugLogger.log("🔧 [INIT] Audio Manager");
    _player = AudioPlayer();

    _player.playerStateStream.listen((state) {
      _playerStateController.add(state);
      if (state.processingState == ProcessingState.completed) {
        seekToNext();
      }
    });

    _player.positionStream.listen((pos) => _positionController.add(pos));
    _player.durationStream.listen((dur) => _durationController.add(dur ?? Duration.zero));
    _player.playbackEventStream.listen((event) {}, onError: (Object e, StackTrace st) {
      DebugLogger.log("❌ ERREUR AUDIO: $e");
    });

    // --- PROTECTION WINDOWS ---
    // On n'active l'égaliseur QUE sur Android
    if (Platform.isAndroid) {
      Future.delayed(const Duration(seconds: 2), () {
        try {
          int sessionId = _player.androidAudioSessionId ?? 0;
          EqualizerFlutter.init(sessionId);
          EqualizerFlutter.setEnabled(true);
          _isEqualizerEnabled = true;
        } catch (e) {}
      });
    }
  }

  Future<void> playTrack(Track track) async {
    _queue.clear();
    _queue.add(track);
    _currentIndex = 0;
    _broadcastQueue();
    await _loadAndPlay(track);
    _loadRecommendations(track);
  }

  Future<void> playPlaylistList(List<Track> tracks, int startIndex) async {
    _queue.clear();
    _queue.addAll(tracks);
    _currentIndex = startIndex;
    _broadcastQueue();
    if (_currentIndex >= 0) await _loadAndPlay(_queue[_currentIndex]);
  }

  void seekToNext() {
    if (_currentIndex + 1 < _queue.length) {
      _currentIndex++;
      _loadAndPlay(_queue[_currentIndex]);
    }
  }

  void seekToPrevious() {
    if (position.inSeconds > 3) {
      _player.seek(Duration.zero);
    } else if (_currentIndex > 0) {
      _currentIndex--;
      _loadAndPlay(_queue[_currentIndex]);
    }
  }

  Future<void> _loadAndPlay(Track track) async {
    _currentTrackController.add(track);
    _saveToHistory(track);

    try {
      if (_player.playing && crossfadeDuration > 0) {
        await _fadeVolume(1.0, 0.0, durationFactor: 0.5); 
      }

      _player.setVolume(1.0); 
      final source = _createAudioSource(track);
      await _player.setAudioSource(source);

      if (crossfadeDuration > 0) {
        _player.setVolume(0.0);
        _player.play();
        _fadeVolume(0.0, 1.0, durationFactor: 0.5); 
      } else {
        _player.setVolume(1.0);
        _player.play();
      }
    } catch (e) {
      DebugLogger.log("❌ Erreur lecture: $e");
      try {
        _player.stop();
        _player.setVolume(1.0);
        await _player.setAudioSource(_createAudioSource(track));
        _player.play();
      } catch (e2) {}
    }
  }

  Future<void> _fadeVolume(double start, double end, {double durationFactor = 1.0}) async {
    final steps = 10;
    double realDuration = crossfadeDuration > 1.5 ? 1.5 : crossfadeDuration; 
    final stepTime = (realDuration * 1000 * durationFactor / steps).round();
    final stepVol = (end - start) / steps;

    for (int i = 1; i <= steps; i++) {
      double vol = start + (stepVol * i);
      if (vol < 0) vol = 0; else if (vol > 1) vol = 1;
      _player.setVolume(vol);
      await Future.delayed(Duration(milliseconds: stepTime));
    }
  }

  Future<void> seek(Duration position) async { await _player.seek(position); }
  Future<void> play() async { await _player.play(); }
  Future<void> pause() async { await _player.pause(); }
  
  Future<void> addToQueue(Track track) async {
    _queue.add(track);
    _broadcastQueue();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    final Track item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    _broadcastQueue();
  }

  void removeFromQueue(int index) {
    if (index >= 0 && index < _queue.length) {
      _queue.removeAt(index);
      _broadcastQueue();
    }
  }
  
  void seekToIndex(int index) {
    if (index >= 0 && index < _queue.length) {
      _currentIndex = index;
      _loadAndPlay(_queue[_currentIndex]);
    }
  }

  AudioSource _createAudioSource(Track track) {
    Uri audioUri;
    if (track.source == 'subsonic' || track.source == 'local') {
      audioUri = Uri.parse(api.getStreamUrl(track));
    } else {
      String cleanTitle = track.title.replaceAll(RegExp(r"\(.*?\)|\[.*?\]"), "").trim();
      audioUri = Uri.https('zenith-ultimate.com', '/resolve_stream', { 'title': cleanTitle, 'artist': track.artist });
    }
    
    final mediaItem = MediaItem(
      id: track.id, album: "Zenith Stream", title: track.title, artist: track.artist, artUri: Uri.tryParse(track.imageUrl),
      extras: { 'source': track.source, 'isHiRes': track.isHiRes, 'isAlbum': track.isAlbum }
    );
    return AudioSource.uri(audioUri, tag: mediaItem, headers: {'User-Agent': 'Mozilla/5.0', 'Accept': '*/*'});
  }

  void setCrossfade(double seconds) { crossfadeDuration = seconds; }
  
  void setEqBand(int index, double gain) {
    eqGains[index] = gain;
    // Protection Windows ici aussi
    if (_isEqualizerEnabled && Platform.isAndroid) {
      try { EqualizerFlutter.setBandLevel(index, (gain * 100).toInt()); } catch (e) {}
    }
  }
  
  void resetEqualizer() {
    for (int i = 0; i < 5; i++) {
      eqGains[i] = 0.0;
      if (_isEqualizerEnabled && Platform.isAndroid) try { EqualizerFlutter.setBandLevel(i, 0); } catch(e){}
    }
  }

  void _broadcastQueue() { _queueController.add(List.unmodifiable(_queue)); }
  
  Future<void> _loadRecommendations(Track track) async {
    if (track.type == 'song' || track.type == 'video') {
       api.getRecommendations(track).then((recs) {
        if (recs.isNotEmpty) {
          for (var r in recs) if (!_queue.any((q) => q.id == r.id)) _queue.add(r);
          _broadcastQueue();
        }
      });
    }
  }
  
  Future<void> _saveToHistory(Track track) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        await Supabase.instance.client.from('history').insert({
          'user_id': user.id, 'track_id': track.id, 'played_at': DateTime.now().toIso8601String(),
          'track_data': { 'id': track.id, 'title': track.title, 'performer': {'name': track.artist}, 'album': {'image': {'large': track.imageUrl}}, 'source': track.source, 'hires': track.isHiRes, 'type': 'track' }
        });
      }
    } catch (e) {}
  }
}