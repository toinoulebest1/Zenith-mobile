import 'package:dio/dio.dart';
import 'track.dart';
import 'debug_logger.dart';

class ApiService {
  final String baseUrl = "https://zenith-ultimate.com"; 
  final Dio _dio = Dio();

  // --- RECHERCHE ---
  Future<List<Track>> search(String query, {String filterType = 'songs'}) async {
    try {
      String apiType = 'track';
      if (filterType == 'albums') apiType = 'album';
      else if (filterType == 'artists') apiType = 'artist';
      else if (filterType == 'playlists') apiType = 'playlist';

      final response = await _dio.get('$baseUrl/search', queryParameters: {
        'q': query,
        'type': apiType, 
      });

      return _parseResponse(response.data, filterType);
    } catch (e) {
      DebugLogger.log("API Search Error: $e");
      return [];
    }
  }

  // --- INFOS ARTISTE ---
  Future<Map<String, dynamic>> getArtistBio(String name, {String? id, String? source}) async {
    try {
      final Map<String, dynamic> params = {'name': name};
      if (id != null) params['id'] = id;
      if (source != null) params['source'] = source;

      final response = await _dio.get('$baseUrl/artist_bio', queryParameters: params);
      return response.data; 
    } catch (e) {
      return {};
    }
  }

  // --- PLAYLISTS ---
  Future<List<Track>> getPlaylistDetails(String id, {String source = 'deezer'}) async {
    try {
      String endpoint = source == 'deezer' ? '$baseUrl/deezer_playlist' : '$baseUrl/yt_playlist';
      final response = await _dio.get(endpoint, queryParameters: {'id': id});
      final data = response.data;
      List<Track> tracks = [];
      if (data != null && data['tracks'] != null) {
        for (var item in data['tracks']) {
          if (item is Map) {
            Map<String, dynamic> trackData = Map<String, dynamic>.from(item);
            trackData['type'] = 'song'; 
            tracks.add(Track.fromJson(trackData));
          }
        }
      }
      return tracks;
    } catch (e) { return []; }
  }

  // --- RECOMMANDATIONS ---
  Future<List<Track>> getRecommendations(Track currentTrack) async {
    List<Track> tracks = [];
    try {
      final response = await _dio.get('$baseUrl/radio_queue', queryParameters: {
        'artist': currentTrack.artist,
        'title': currentTrack.title,
      });
      if (response.data is List) {
        tracks = (response.data as List).map((item) => Track.fromJson(Map<String, dynamic>.from(item))).toList();
        tracks.removeWhere((t) => t.id == currentTrack.id);
      }
    } catch (e) {}

    if (tracks.isEmpty) {
      try {
        final response = await _dio.get('$baseUrl/get_watch_playlist', queryParameters: {'videoId': currentTrack.id});
        tracks = _parseResponse(response.data, 'songs');
      } catch (e) {}
    }
    return tracks;
  }

  // --- STREAM ---
  String getStreamUrl(Track track) {
    if (track.source == 'subsonic') return '$baseUrl/stream_subsonic/${track.id}';
    return '$baseUrl/stream/${track.id}';
  }

  // --- PAROLES ---
  Future<Map<String, dynamic>> getLyrics(String artist, String title, int duration) async {
    try {
      final response = await _dio.get('$baseUrl/lyrics', queryParameters: {'artist': artist, 'title': title, 'duration': duration});
      return response.data;
    } catch (e) { return {'error': true}; }
  }

  // --- TRADUCTION (CORRIGÉ ICI) ---
  Future<List<String>> translateLines(List<String> lines) async {
    final url = '$baseUrl/translate_lines';
    DebugLogger.log("🌐 [API] POST $url");
    
    try {
      final response = await _dio.post(
        url,
        data: {
          'lines': lines,
          'source_lang': 'auto', 
          'target_lang': 'fr'    
        },
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );

      // --- CORRECTION DU PARSING ---
      // On vérifie d'abord la clé 'translated' vue dans tes logs
      if (response.data is Map && response.data['translated'] != null) {
        return List<String>.from(response.data['translated']);
      } 
      // Fallback au cas où l'API change
      else if (response.data is Map && response.data['translated_lines'] != null) {
        return List<String>.from(response.data['translated_lines']);
      } 
      else if (response.data is List) {
        return List<String>.from(response.data);
      }

      DebugLogger.log("⚠️ [API] Format de réponse inconnu ! Reçu: ${response.data}");
      return [];
    } catch (e) {
      DebugLogger.log("❌ [API] Erreur Traduction: $e");
      return [];
    }
  }

  // --- HELPER ---
  List<Track> _parseResponse(dynamic data, String filterType) {
    List<Track> results = [];
    if (data is Map) {
      List? list;
      if (filterType == 'songs' || filterType == 'track') list = data['tracks'];
      else if (filterType == 'albums') list = data['albums'];
      else if (filterType == 'artists') list = data['artists'];
      else if (filterType == 'playlists') list = data['playlists'] ?? data['external_playlists'];

      if (list == null) {
         if (data['tracks'] != null) list = data['tracks'];
         else if (data['albums'] != null) list = data['albums'];
         else if (data['results'] != null) list = data['results'];
      }

      if (list != null) {
        for (var item in list) {
          if (item is Map) {
             final Map<String, dynamic> safeItem = Map<String, dynamic>.from(item);
             if (!safeItem.containsKey('type')) {
                if (filterType == 'albums') safeItem['type'] = 'album';
                else if (filterType == 'artists') safeItem['type'] = 'artist';
                else if (filterType == 'playlists') safeItem['type'] = 'playlist';
             }
             results.add(Track.fromJson(safeItem));
          }
        }
      }
    } else if (data is List) {
      for (var item in data) {
        if (item is Map) results.add(Track.fromJson(Map<String, dynamic>.from(item)));
      }
    }
    return results;
  }
}