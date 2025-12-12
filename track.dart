class Track {
  final String id;
  final String title;
  final String artist;
  final String imageUrl;
  final String source;
  final bool isHiRes;
  final bool isAlbum;
  final String type;
  final String? importedFrom; // Nouveau champ pour le badge Spotify

  Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.imageUrl,
    required this.source,
    required this.isHiRes,
    required this.isAlbum,
    required this.type,
    this.importedFrom,
  });

  factory Track.fromJson(Map<String, dynamic> json) {
    String source = json['source'] ?? 'qobuz';
    String type = json['resultType'] ?? json['type'] ?? 'song';
    if (type == 'track' || type == 'video') type = 'song';

    // Logique Artiste inchangée...
    String artistName = 'Inconnu';
    if (json['performer'] != null && json['performer'] is Map) {
      artistName = json['performer']['name'] ?? 'Inconnu';
    } else if (json['artist'] != null) {
      if (json['artist'] is Map) {
        artistName = json['artist']['name'] ?? 'Inconnu';
      } else {
        artistName = json['artist'].toString();
      }
    } else if (json['artists'] != null && json['artists'] is List && (json['artists'] as List).isNotEmpty) {
       artistName = json['artists'][0]['name'] ?? 'Artiste Divers';
    }
    if (type == 'artist' && artistName == 'Inconnu') {
      artistName = json['name'] ?? json['title'] ?? 'Artiste';
    }

    // Logique Image inchangée...
    String img = 'https://placehold.co/300x300/1a1a1a/666666?text=Zenith';
    String? rawImg;

    if (json['thumbnails'] != null && (json['thumbnails'] as List).isNotEmpty) {
      rawImg = (json['thumbnails'] as List).last['url'];
    } else if (json['album'] != null && json['album']['image'] != null) {
      if (json['album']['image'] is Map) {
         rawImg = json['album']['image']['large'] ?? json['album']['image']['medium'];
      } else if (json['album']['image'] is String) {
         rawImg = json['album']['image'];
      }
    } 
    
    if (rawImg == null && json['image'] != null) {
       if (json['image'] is Map) rawImg = json['image']['large'];
       else rawImg = json['image'];
    }
    if (rawImg == null && json['img'] != null) rawImg = json['img'];
    if (rawImg == null && json['picture'] != null) {
       if (json['picture'] is Map) rawImg = json['picture']['medium'];
       else rawImg = json['picture'];
    }

    if (rawImg != null && rawImg.isNotEmpty) {
      if (source == 'subsonic' && !rawImg.startsWith('http')) {
        img = "https://zenith-ultimate.com/get_subsonic_cover/$rawImg";
      } else {
        if (rawImg.contains('_300')) img = rawImg.replaceAll('_300', '_600');
        else if (rawImg.contains('264x264')) img = rawImg.replaceAll('264x264', '1000x1000');
        else img = rawImg;
      }
    }
    if (img.isEmpty) img = 'https://placehold.co/300x300/1a1a1a/666666?text=Zenith';

    bool hiRes = false;
    if (json['hires'] == true || json['is_hires'] == true || json['badge'] == 'Hi-Res') hiRes = true;
    if (json['maximum_bit_depth'] != null && (json['maximum_bit_depth'] is int) && (json['maximum_bit_depth'] as int) > 16) hiRes = true;

    return Track(
      id: json['id']?.toString() ?? json['videoId']?.toString() ?? '',
      title: json['title'] ?? json['name'] ?? 'Sans titre',
      artist: artistName,
      imageUrl: img,
      source: source,
      isHiRes: hiRes,
      isAlbum: (type == 'album'),
      type: type,
      importedFrom: json['imported_from'], // Récupération du tag Spotify
    );
  }
}