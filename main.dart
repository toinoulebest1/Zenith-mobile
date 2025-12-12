import 'dart:ui';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';

// --- VOS FICHIERS ---
import 'api_service.dart';
import 'track.dart';
import 'login_page.dart';
import 'queue_page.dart';
import 'library_pages.dart';
import 'audio_manager.dart';
import 'mini_player.dart';
import 'playlist_details_page.dart';
import 'badges.dart';
import 'artist_page.dart';
import 'audio_fx_sheet.dart';
import 'debug_logger.dart';
import 'modern_background.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

void togglePage(BuildContext context, Widget page, String routeName) {
  bool isAlreadyOnTop = false;
  navigatorKey.currentState?.popUntil((route) {
    if (route.settings.name == routeName) isAlreadyOnTop = true;
    return true;
  });
  if (isAlreadyOnTop) navigatorKey.currentState?.pop();
  else navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => page, settings: RouteSettings(name: routeName)));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (FlutterErrorDetails details) { FlutterError.dumpErrorToConsole(details); };

  try {
    // JustAudioBackground : Uniquement sur Mobile (Android/iOS) pour éviter les crashs Windows
    if (Platform.isAndroid || Platform.isIOS) {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.ryanheise.bg_demo.channel.audio',
        androidNotificationChannelName: 'Audio playback',
        androidNotificationOngoing: true,
      );
    }
    
    await Supabase.initialize(
      url: 'https://mzxfcvzqxgslyopkkaej.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im16eGZjdnpxeGdzbHlvcGtrYWVqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjM3NTg2ODAsImV4cCI6MjA3OTMzNDY4MH0.xUvrW-TmUBl6eQIxRWbdItkW9xPtsalFNo0ICY-6A_o',
    );
    
    await AudioManager().init();
  } catch (e) { print("ERREUR FATALE: $e"); }

  // Gestionnaire d'erreur visuel
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: Colors.blue.shade900,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("ERREUR D'APPLICATION", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
                const SizedBox(height: 10),
                Text("${details.exception}", style: const TextStyle(color: Colors.white70, fontSize: 14)),
              ],
            ),
          ),
        ),
      ),
    );
  };

  runApp(const ZenithApp());
}

class ZenithApp extends StatelessWidget {
  const ZenithApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zenith Ultimate',
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      // IMPORTANT : Pas de shortcuts ici pour laisser le clavier natif TV fonctionner
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF050505),
        primaryColor: const Color(0xFF00d2ff),
        textTheme: GoogleFonts.outfitTextTheme(Theme.of(context).textTheme).apply(bodyColor: Colors.white, displayColor: Colors.white),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Overlay(initialEntries: [
          OverlayEntry(builder: (context) => Stack(children: [
            // Fond et Application
            if (child != null) Positioned.fill(child: child),
            
            // MiniPlayer qui remonte avec le clavier (viewInsets.bottom)
            Positioned(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 0,
              right: 0,
              child: const Material(type: MaterialType.transparency, child: MiniPlayer())
            )
          ]))
        ]);
      },
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        return Supabase.instance.client.auth.currentSession != null ? const HomeScreen() : const LoginPage();
      },
    );
  }
}

// --- ÉCRAN PRINCIPAL ---
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AudioManager _audio = AudioManager();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  
  // FocusNode pour la recherche sur TV
  final FocusNode _searchFocusNode = FocusNode(); 
  
  int _selectedIndex = 0;
  String _selectedFilter = 'songs';
  final Map<String, String> _filters = {'Titres': 'songs', 'Albums': 'albums', 'Artistes': 'artists', 'Playlists': 'playlists'};
  List<Track> _results = [];
  bool _isLoading = false;
  String _username = "Invité";
  String? _currentTrackId;
  String? _currentTrackImage;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    
    // Protection anti-crash pour Windows (DisplayMode est Android only)
    if (Platform.isAndroid) {
      FlutterDisplayMode.setHighRefreshRate().catchError((_) {});
    }

    _audio.currentTrackStream.listen((track) {
      if (track != null && mounted) {
        setState(() {
          _currentTrackId = track.id;
          _currentTrackImage = track.imageUrl;
        });
      }
    });
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      try {
        final data = await Supabase.instance.client.from('profiles').select('username').eq('id', user.id).maybeSingle();
        if (data != null && data['username'] != null) setState(() { _username = data['username']; });
      } catch (e) { setState(() { _username = user.userMetadata?['username'] ?? "Mélomane"; }); }
    }
  }

  void _performSearch() async {
    if (_searchController.text.isEmpty) {
      setState(() { _results = []; _isLoading = false; });
      FocusScope.of(context).unfocus();
      return;
    }
    
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    final tracks = await _audio.api.search(_searchController.text, filterType: _selectedFilter);
    setState(() { _results = tracks; _isLoading = false; _selectedIndex = 0; });
  }

  void _onPlay(Track track) {
    if (track.type == 'playlist') {
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (context) => PlaylistDetailsPage(playlist: track)));
    } else if (track.type == 'artist') {
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (context) => ArtistPage(artistName: track.title, artistId: track.id, source: track.source)));
    } else {
      _audio.playTrack(track);
    }
  }

  // Calcul dynamique des colonnes (TV/PC vs Mobile)
  int _getCrossAxisCount(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width > 1200) return 5;
    if (width > 800) return 4;
    if (width > 600) return 3;
    return 2;
  }

  Widget _buildDrawer() {
    final user = Supabase.instance.client.auth.currentUser;
    return Drawer(
      backgroundColor: const Color(0xFF14141E).withOpacity(0.98),
      child: ListView(padding: EdgeInsets.zero, children: [
        DrawerHeader(decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.1)))), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(FontAwesomeIcons.infinity, color: Colors.white, size: 40), const SizedBox(height: 15), Text("ZENITH", style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: const Color(0xFF00d2ff))), if (user != null) Padding(padding: const EdgeInsets.only(top: 8.0), child: Text(user.email ?? "Email masqué", style: const TextStyle(color: Colors.grey, fontSize: 12)))])),
        _buildNavItem(FontAwesomeIcons.magnifyingGlass, "Accueil", () { setState(() => _selectedIndex = 0); Navigator.pop(context); }),
        _buildNavItem(Icons.favorite_border, "Favoris", () { setState(() => _selectedIndex = 1); Navigator.pop(context); }),
        _buildNavItem(Icons.history, "Historique", () { setState(() => _selectedIndex = 2); Navigator.pop(context); }),
        _buildNavItem(Icons.list, "Mes Playlists", () { Navigator.pop(context); }),
        _buildNavItem(Icons.tune, "Audio FX", () { Navigator.pop(context); showModalBottomSheet(context: context, backgroundColor: Colors.transparent, isScrollControlled: true, builder: (context) => const AudioFXSheet()); }),
        _buildNavItem(Icons.queue_music, "File d'attente", () { Navigator.pop(context); togglePage(context, const QueuePage(), 'QueuePage'); }),
        _buildNavItem(Icons.bug_report, "Console Debug", () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => DebugLogPage())); }),
        const Divider(color: Colors.white10),
        ListTile(leading: Icon(user != null ? Icons.logout : Icons.login, color: Colors.white), title: Text(user != null ? "Déconnexion" : "Connexion", style: const TextStyle(color: Colors.white)), onTap: () async { Navigator.pop(context); if (user != null) await Supabase.instance.client.auth.signOut(); else Navigator.push(context, MaterialPageRoute(builder: (context) => const LoginPage())); }),
      ]),
    );
  }

  Widget _buildNavItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(leading: Icon(icon, color: Colors.grey, size: 20), title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16)), onTap: onTap, dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 5));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey, drawer: _buildDrawer(),
      body: Stack(
        children: [
          // 1. Fond Animé
          const Positioned.fill(child: ModernBackground()),
          
          // 2. Pochette floutée
          Positioned.fill(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 1000),
                child: _currentTrackImage != null
                    ? CachedNetworkImage(
                        key: ValueKey<String>(_currentTrackImage!),
                        imageUrl: _currentTrackImage!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        color: Colors.black.withOpacity(0.4),
                        colorBlendMode: BlendMode.darken,
                        placeholder: (context, url) => Container(color: Colors.transparent),
                        errorWidget: (context, url, error) => Container(color: Colors.transparent),
                      )
                    : Container(key: const ValueKey("empty_bg"), color: Colors.transparent),
              ),
            ),
          ),
          
          // 3. Contenu
          SafeArea(child: Column(children: [
            Padding(padding: const EdgeInsets.all(20.0), child: Column(children: [
              Row(children: [IconButton(icon: const Icon(FontAwesomeIcons.bars, color: Colors.white), onPressed: () => _scaffoldKey.currentState?.openDrawer()), const SizedBox(width: 10), Expanded(child: Container(height: 50, decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(25), border: Border.all(color: Colors.white.withOpacity(0.2))), child: TextField(focusNode: _searchFocusNode, controller: _searchController, style: const TextStyle(color: Colors.white), decoration: InputDecoration(hintText: 'Rechercher...', border: InputBorder.none, prefixIcon: const Icon(Icons.search, color: Color(0xFF00d2ff)), contentPadding: const EdgeInsets.symmetric(vertical: 13)), onSubmitted: (_) => _performSearch()))), const SizedBox(width: 10), IconButton(icon: const Icon(Icons.send, color: Color(0xFF00d2ff)), onPressed: _performSearch)]),
              if (_selectedIndex == 0 && _results.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 15), child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: _filters.entries.map((e) => Padding(padding: const EdgeInsets.only(right: 10), child: ChoiceChip(label: Text(e.key), selected: _selectedFilter == e.value, onSelected: (b) { if(b) { setState(() => _selectedFilter = e.value); _performSearch(); } }, selectedColor: const Color(0xFF00d2ff), labelStyle: TextStyle(color: _selectedFilter == e.value ? Colors.black : Colors.white)))).toList()))),
            ])),
            Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 140), child: IndexedStack(index: _selectedIndex, children: [
              // On passe la grille calculée
              HomeView(gridColumns: _getCrossAxisCount(context), isLoading: _isLoading, results: _results, onPlay: _onPlay, onQueue: _audio.addToQueue, username: _username, currentTrackId: _currentTrackId),
              FavoritesView(onPlay: _audio.playTrack, currentTrackId: _currentTrackId),
              HistoryView(onPlay: _audio.playTrack, currentTrackId: _currentTrackId),
            ]))),
          ])),
        ],
      ),
    );
  }
}

// --- HOME VIEW ---
class HomeView extends StatefulWidget {
  final bool isLoading;
  final List<Track> results;
  final Function(Track) onPlay;
  final Function(Track) onQueue;
  final String username;
  final String? currentTrackId;
  final int gridColumns;

  const HomeView({
    super.key, required this.isLoading, required this.results, required this.onPlay, required this.onQueue, required this.username, this.currentTrackId, required this.gridColumns
  });
  @override State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  List<Track> _recentTracks = [];
  List<Track> _favoriteTracks = [];
  bool _isLoadingHome = true;

  @override void initState() { super.initState(); _loadHomeData(); }

  Future<void> _loadHomeData() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final historyData = await Supabase.instance.client.from('history').select('track_data').eq('user_id', user.id).order('played_at', ascending: false).limit(10);
      final favoritesData = await Supabase.instance.client.from('favorites').select('track_data').eq('user_id', user.id).order('created_at', ascending: false).limit(10);
      if (mounted) {
        setState(() {
          _recentTracks = (historyData as List).map((e) => Track.fromJson(e['track_data'])).toList();
          final ids = <String>{}; _recentTracks.retainWhere((x) => ids.add(x.id)); 
          _favoriteTracks = (favoritesData as List).map((e) => Track.fromJson(e['track_data'])).toList();
          _isLoadingHome = false;
        });
      }
    } catch (e) { if (mounted) setState(() => _isLoadingHome = false); }
  }

  String _getGreeting() { final hour = DateTime.now().hour; if (hour < 18) return "Bonjour"; return "Bonsoir"; }

  @override
  Widget build(BuildContext context) {
    if (widget.results.isNotEmpty || widget.isLoading) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: Text("Résultats de recherche", style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white))),
          Expanded(child: widget.isLoading ? const Center(child: CircularProgressIndicator(color: Color(0xFF00d2ff))) : GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 15), 
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: widget.gridColumns, childAspectRatio: 0.75, crossAxisSpacing: 15, mainAxisSpacing: 15), 
            itemCount: widget.results.length, 
            itemBuilder: (context, index) => _buildTrackCard(widget.results[index], index)
          )),
      ]);
    }
    return RefreshIndicator(
      onRefresh: _loadHomeData, color: const Color(0xFF00d2ff), backgroundColor: const Color(0xFF14141E),
      child: SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 30), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_getGreeting(), style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.7))), Text(widget.username, style: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white))])),
            if (_isLoadingHome) const Center(child: CircularProgressIndicator(color: Color(0xFF00d2ff)))
            else ...[
              if (_recentTracks.isNotEmpty) ...[_buildSectionTitle("Reprendre l'écoute", Icons.history), SizedBox(height: 220, child: ListView.separated(padding: const EdgeInsets.symmetric(horizontal: 20), scrollDirection: Axis.horizontal, itemCount: _recentTracks.length, separatorBuilder: (_, __) => const SizedBox(width: 15), itemBuilder: (context, index) => _buildHorizontalCard(_recentTracks[index]))), const SizedBox(height: 30)],
              if (_favoriteTracks.isNotEmpty) ...[_buildSectionTitle("Vos Favoris", Icons.favorite), SizedBox(height: 220, child: ListView.separated(padding: const EdgeInsets.symmetric(horizontal: 20), scrollDirection: Axis.horizontal, itemCount: _favoriteTracks.length, separatorBuilder: (_, __) => const SizedBox(width: 15), itemBuilder: (context, index) => _buildHorizontalCard(_favoriteTracks[index]))), const SizedBox(height: 30)],
              if (_recentTracks.isEmpty && _favoriteTracks.isEmpty) Center(child: Column(children: [const SizedBox(height: 50), Icon(Icons.music_note, size: 60, color: Colors.white.withOpacity(0.1)), const SizedBox(height: 20), const Text("Commencez à écouter de la musique\npour remplir votre accueil !", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))])),
            ],
      ])),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) { return Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15), child: Row(children: [Icon(icon, color: const Color(0xFF00d2ff), size: 20), const SizedBox(width: 10), Text(title, style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white))])); }
  
  Widget _buildHorizontalCard(Track track) { 
    final isActive = widget.currentTrackId == track.id; 
    return TVFocusWrapper(
      onTap: () => widget.onPlay(track), onLongPress: () => widget.onQueue(track),
      child: SizedBox(width: 140, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))], border: isActive ? Border.all(color: const Color(0xFF00d2ff), width: 2) : null), child: Stack(children: [ClipRRect(borderRadius: BorderRadius.circular(16), child: CachedNetworkImage(imageUrl: track.imageUrl, fit: BoxFit.cover, width: double.infinity, height: double.infinity, errorWidget: (context, url, error) => Container(color: Colors.grey[900], child: const Icon(Icons.music_note)))), if (isActive) Container(decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), borderRadius: BorderRadius.circular(16)), child: const Center(child: Icon(Icons.equalizer, color: Color(0xFF00d2ff), size: 30))), Positioned(top: 8, right: 8, child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: buildTrackBadges(track)))]))), const SizedBox(height: 10), Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12))]))
    ); 
  }
  
  Widget _buildTrackCard(Track track, int index) { 
    final isActive = widget.currentTrackId == track.id; 
    return FadeInSlide(delay: index * 50, child: TVFocusWrapper(
      onTap: () => widget.onPlay(track), onLongPress: () => widget.onQueue(track), 
      child: Container(decoration: BoxDecoration(color: isActive ? const Color(0xFF00d2ff).withOpacity(0.2) : Colors.black.withOpacity(0.3), borderRadius: BorderRadius.circular(16), border: Border.all(color: isActive ? const Color(0xFF00d2ff) : Colors.white.withOpacity(0.1))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Stack(children: [Container(width: double.infinity, margin: const EdgeInsets.all(10), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: CachedNetworkImage(imageUrl: track.imageUrl, fit: BoxFit.cover, errorWidget: (context, url, error) => const Icon(Icons.music_note)))), Positioned(top: 18, right: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: buildTrackBadges(track)))])), Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)), GestureDetector(onTap: () => navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => ArtistPage(artistName: track.artist, source: track.source))), child: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12, decoration: TextDecoration.underline)))]))]))
    )); 
  }
}

class FadeInSlide extends StatefulWidget { final Widget child; final int delay; const FadeInSlide({super.key, required this.child, required this.delay}); @override State<FadeInSlide> createState() => _FadeInSlideState(); }
class _FadeInSlideState extends State<FadeInSlide> with SingleTickerProviderStateMixin { late AnimationController _c; late Animation<Offset> _o; late Animation<double> _f; @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600)); _o = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut)); _f = Tween<double>(begin: 0, end: 1).animate(_c); Future.delayed(Duration(milliseconds: widget.delay), () { if(mounted) _c.forward(); }); } @override void dispose() { _c.dispose(); super.dispose(); } @override Widget build(BuildContext context) { return FadeTransition(opacity: _f, child: SlideTransition(position: _o, child: widget.child)); } }

// --- PAGE PAROLES AVEC TRADUCTION ---
class LyricsPage extends StatefulWidget { 
  final Track track; 
  const LyricsPage({super.key, required this.track}); 
  @override State<LyricsPage> createState() => _LyricsPageState(); 
}

class _LyricsPageState extends State<LyricsPage> { 
  final AudioManager _audio = AudioManager();
  List<Map<String, dynamic>> _lOriginal = []; 
  List<Map<String, dynamic>> _lTranslation = []; 
  List<Map<String, dynamic>> get _currentLyrics => (_showTranslation && _lTranslation.isNotEmpty) ? _lTranslation : _lOriginal;
  bool _isLoading = true; 
  bool _isTranslating = false;
  bool _showTranslation = false;
  final ScrollController _sc = ScrollController();
  int _idx = -1;
  bool _userScroll = false;
  Timer? _userScrollTimer;
  late Track _displayTrack;
  StreamSubscription? _playerSub;
  final double _itemHeight = 60.0;

  @override void initState() { 
    super.initState();
    _displayTrack = widget.track;
    _load();
    _playerSub = _audio.currentTrackStream.listen((track) {
      if (track != null && track.id != _displayTrack.id && mounted) {
         setState(() { _displayTrack = track; _isLoading = true; _lOriginal = []; _lTranslation = []; _idx = -1; _showTranslation = false; _isTranslating = false; }); _load();
      }
    });
  }

  @override void dispose() { _sc.dispose(); _userScrollTimer?.cancel(); _playerSub?.cancel(); super.dispose(); }

  Future<void> _load() async {
    final d = await _audio.api.getLyrics(_displayTrack.artist, _displayTrack.title, _audio.duration.inSeconds);
    if (!mounted) return;
    String raw = d['lyrics'] ?? '';
    if (raw.isEmpty) { setState(() { _lOriginal = [{'time': 0, 'text': 'Paroles indisponibles'}]; _isLoading = false; }); return; }
    List<Map<String, dynamic>> parsed = [];
    final regex = RegExp(r'\[(\d{2}):(\d{2})[.:](\d{2,3})\](.*)');
    for (var line in raw.split('\n')) {
      line = line.trim();
      final match = regex.firstMatch(line);
      if (match != null) {
        final m = int.parse(match.group(1)!);
        final s = int.parse(match.group(2)!);
        final msStr = match.group(3)!;
        final ms = int.parse(msStr) * (msStr.length == 2 ? 10 : 1);
        parsed.add({'time': (m * 60000) + (s * 1000) + ms, 'text': match.group(4)!.trim()});
      }
    }
    if (parsed.isEmpty) parsed = [{'time': 0, 'text': raw}];
    setState(() { _lOriginal = parsed; _isLoading = false; });
  }

  Future<void> _toggleTranslation() async {
    if (_showTranslation) { setState(() => _showTranslation = false); return; }
    if (_lTranslation.isNotEmpty) { setState(() => _showTranslation = true); return; }
    setState(() => _isTranslating = true);
    
    List<String> originalLines = _lOriginal.map((e) => (e['text'] ?? "").toString()).toList();
    List<String> translatedLines = await _audio.api.translateLines(originalLines);
    
    if (mounted) {
      if (translatedLines.isNotEmpty && translatedLines.length == originalLines.length) {
        List<Map<String, dynamic>> merged = [];
        for (int i = 0; i < _lOriginal.length; i++) {
          merged.add({'time': _lOriginal[i]['time'], 'text': translatedLines[i]});
        }
        setState(() { _lTranslation = merged; _showTranslation = true; });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Erreur de traduction")));
      }
      setState(() => _isTranslating = false);
    }
  }

  void _scrollTo(int index) {
    if (_userScroll || !_sc.hasClients) return;
    if (index < 0 || index >= _currentLyrics.length) return;
    double targetOffset = index * _itemHeight;
    _sc.animateTo(targetOffset, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true, 
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, actions: [
          Padding(padding: const EdgeInsets.only(right: 20), child: _isTranslating ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : IconButton(onPressed: _toggleTranslation, icon: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: Icon(Icons.translate, key: ValueKey(_showTranslation), color: _showTranslation ? const Color(0xFF00d2ff) : Colors.white, size: 28))))
      ]),
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: AnimatedSwitcher(duration: const Duration(milliseconds: 800), child: ImageFiltered(key: ValueKey(_displayTrack.imageUrl), imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60), child: CachedNetworkImage(imageUrl: _displayTrack.imageUrl, fit: BoxFit.cover, width: double.infinity, height: double.infinity, color: Colors.black.withOpacity(0.6), colorBlendMode: BlendMode.darken)))),
        SafeArea(child: Column(children: [
          const SizedBox(height: 20),
          Text(_displayTrack.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(_displayTrack.artist, style: const TextStyle(fontSize: 16, color: Colors.grey), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (_showTranslation) Padding(padding: const EdgeInsets.only(top: 5), child: Text("Traduction Française", style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF00d2ff), fontWeight: FontWeight.bold))),
          const SizedBox(height: 20),
          Expanded(child: _isLoading ? const Center(child: CircularProgressIndicator(color: Color(0xFF00d2ff))) :
            LayoutBuilder(builder: (context, constraints) {
                final double listHeight = constraints.maxHeight;
                final double verticalPadding = (listHeight / 2) - (_itemHeight / 2) - 100.0;
                return NotificationListener<ScrollNotification>(
                  onNotification: (n) { if (n is ScrollStartNotification && n.dragDetails != null) { _userScroll = true; _userScrollTimer?.cancel(); } if (n is ScrollEndNotification && n.dragDetails != null) { _userScrollTimer = Timer(const Duration(seconds: 3), () { if (mounted) setState(() => _userScroll = false); }); } return false; },
                  child: StreamBuilder<Duration>(stream: _audio.positionStream, builder: (ctx, snap) {
                      final pos = snap.data?.inMilliseconds ?? 0;
                      final activeList = _currentLyrics; 
                      int active = 0;
                      for(int i=0; i< activeList.length; i++) { if (pos >= activeList[i]['time']) active = i; else break; }
                      if (active != _idx) { _idx = active; WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(active)); }
                      return ListView.builder(controller: _sc, padding: EdgeInsets.symmetric(vertical: verticalPadding > 0 ? verticalPadding : 0, horizontal: 20), itemExtent: _itemHeight, itemCount: activeList.length, itemBuilder: (c, i) {
                          final isActive = i == active;
                          return GestureDetector(onTap: () { _audio.seek(Duration(milliseconds: activeList[i]['time'])); setState(() => _userScroll = false); _scrollTo(i); }, child: AnimatedDefaultTextStyle(duration: const Duration(milliseconds: 300), style: TextStyle(fontSize: isActive ? 28 : 18, fontWeight: isActive ? FontWeight.w900 : FontWeight.normal, color: isActive ? (_showTranslation ? const Color(0xFF00d2ff) : Colors.white) : Colors.white38), child: Container(alignment: Alignment.center, child: Text(activeList[i]['text'], textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis))));
                      });
                  })
                );
            })
          )
        ]))
      ])
    );
  }
}

// --- TV WRAPPER (INDISPENSABLE POUR LE FOCUS) ---
class TVFocusWrapper extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const TVFocusWrapper({super.key, required this.child, required this.onTap, this.onLongPress});
  @override State<TVFocusWrapper> createState() => _TVFocusWrapperState();
}

class _TVFocusWrapperState extends State<TVFocusWrapper> {
  bool _isFocused = false;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap, onLongPress: widget.onLongPress,
      onFocusChange: (value) => setState(() => _isFocused = value),
      child: AnimatedScale(
        scale: _isFocused ? 1.05 : 1.0, duration: const Duration(milliseconds: 200),
        child: Container(
          decoration: BoxDecoration(
            border: _isFocused ? Border.all(color: Colors.white, width: 3) : null,
            borderRadius: BorderRadius.circular(16),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}