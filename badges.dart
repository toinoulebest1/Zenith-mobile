import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'track.dart';

class ZenithBadge extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const ZenithBadge({
    super.key,
    required this.text,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    // Style basé sur votre CSS (.type-badge)
    // font-size: 9px; font-weight: 800; padding: 2px 6px; border-radius: 4px;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        // Effet GLOW (box-shadow: 0 0 10px var(--color))
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.6),
            blurRadius: 10,
            spreadRadius: 0,
            offset: const Offset(0, 0),
          )
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white, // Texte blanc pour contraste sur fonds colorés
              fontSize: 9,
              fontWeight: FontWeight.w900, // Correspond à font-weight: 800
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

// Fonction pour générer la liste des badges selon la Track
List<Widget> buildTrackBadges(Track track) {
  List<Widget> badges = [];

  // Couleurs exactes de style.css
  const primaryColor = Color(0xFF00d2ff);   // --primary (Cyan)
  const secondaryColor = Color(0xFFff0055); // --secondary (Rose/Rouge)
  const artistColor = Color(0xFF9d4edd);    // .badge-artist (Violet)
  const spotifyGreen = Color(0xFF1DB954);   // .badge-spotify

  // 1. Badge TYPE (Album / Artiste / Playlist)
  if (track.type == 'album') {
    badges.add(const ZenithBadge(text: "ALBUM", color: secondaryColor));
  } else if (track.type == 'artist') {
    badges.add(const ZenithBadge(text: "ARTISTE", color: artistColor));
  } else if (track.type == 'playlist') {
    // Dans index.html, les playlists utilisent le style secondary (#ff0055)
    badges.add(const ZenithBadge(text: "PLAYLIST", color: secondaryColor));
  }

  // 2. Badge HI-RES
  // Exclut Subsonic, YT, Deezer (basique), et les types non-tracks
  if (track.isHiRes && 
      track.source != 'subsonic' && 
      track.source != 'ytmusic' && 
      track.source != 'deezer' && 
      track.type != 'playlist' && 
      track.type != 'artist') {
    badges.add(const Padding(
      padding: EdgeInsets.only(top: 4),
      child: ZenithBadge(text: "HI-RES", color: primaryColor),
    ));
  }

  // 3. Badge SPOTIFY
  if (track.importedFrom == 'spotify') {
    badges.add(const Padding(
      padding: EdgeInsets.only(top: 4),
      child: ZenithBadge(text: "SPOTIFY", color: spotifyGreen, icon: FontAwesomeIcons.spotify),
    ));
  }

  return badges;
}