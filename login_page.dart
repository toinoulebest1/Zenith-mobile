import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  
  // FocusNodes pour la navigation TV
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _buttonFocus = FocusNode();

  bool _isLoading = false;
  bool _isLogin = true;

  @override
  void initState() {
    super.initState();
    // CORRECTION : On NE demande PLUS le focus au démarrage.
    // L'utilisateur doit naviguer lui-même pour éviter l'ouverture brutale du clavier.
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _buttonFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _isLoading = true);
    try {
      if (_isLogin) {
        await Supabase.instance.client.auth.signInWithPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        await Supabase.instance.client.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Compte créé ! Connectez-vous.")));
          setState(() => _isLogin = true);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Erreur : ${e.toString().split(':').last.trim()}")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Détection écran large (TV / PC / Tablette)
    final bool isWideScreen = MediaQuery.of(context).size.width > 600;

    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      body: Center(
        child: isWideScreen 
          ? _buildTVLayout()      // Layout Horizontal (Split)
          : _buildMobileLayout(), // Layout Vertical classique
      ),
    );
  }

  // --- LAYOUT TV (LOGO GAUCHE / FORM DROITE) ---
  Widget _buildTVLayout() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 30),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(FontAwesomeIcons.infinity, color: Colors.white, size: 100),
                const SizedBox(height: 20),
                Text("ZENITH", style: GoogleFonts.outfit(fontSize: 60, fontWeight: FontWeight.bold, color: const Color(0xFF00d2ff), letterSpacing: 5)),
                Text(_isLogin ? "Bon retour parmi nous" : "Créer un compte", style: const TextStyle(color: Colors.grey, fontSize: 20)),
              ],
            ),
          ),
          const SizedBox(width: 40),
          Expanded(
            flex: 5,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(
                  color: const Color(0xFF14141E),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 20)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _buildFormChildren(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- LAYOUT MOBILE ---
  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(FontAwesomeIcons.infinity, color: Colors.white, size: 60),
          const SizedBox(height: 20),
          Text("ZENITH", textAlign: TextAlign.center, style: GoogleFonts.outfit(fontSize: 40, fontWeight: FontWeight.bold, color: const Color(0xFF00d2ff))),
          const SizedBox(height: 40),
          ..._buildFormChildren(),
        ],
      ),
    );
  }

  // --- FORMULAIRE ---
  List<Widget> _buildFormChildren() {
    return [
      // EMAIL (Mode TV corrigé)
      TVInput(
        controller: _emailController,
        focusNode: _emailFocus,
        icon: Icons.email,
        hint: "Email",
        nextFocus: _passwordFocus,
      ),
      
      const SizedBox(height: 20),

      // PASSWORD (Mode TV corrigé)
      TVInput(
        controller: _passwordController,
        focusNode: _passwordFocus,
        icon: Icons.lock,
        hint: "Mot de passe",
        isPassword: true,
        nextFocus: _buttonFocus, 
      ),

      const SizedBox(height: 30),

      _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00d2ff)))
          : TVActionButton(
              focusNode: _buttonFocus,
              text: _isLogin ? "SE CONNECTER" : "S'INSCRIRE",
              onPressed: _submit,
            ),

      const SizedBox(height: 20),

      Center(
        child: TextButton(
          onPressed: () => setState(() => _isLogin = !_isLogin),
          child: Text(
            _isLogin ? "Pas encore de compte ? Créer un compte" : "J'ai déjà un compte",
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ),
      ),
    ];
  }
}

// ==========================================
// WIDGETS SPÉCIAUX TV (KEYBOARD FIX)
// ==========================================

class TVInput extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final IconData icon;
  final String hint;
  final bool isPassword;
  final FocusNode? nextFocus;

  const TVInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.icon,
    required this.hint,
    this.isPassword = false,
    this.nextFocus,
  });

  @override
  State<TVInput> createState() => _TVInputState();
}

class _TVInputState extends State<TVInput> {
  bool _hasFocus = false;
  bool _isEditing = false; // Nouvel état pour savoir si on tape

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(() {
      if (mounted) setState(() => _hasFocus = widget.focusNode.hasFocus);
      // Si on perd le focus, on arrête l'édition
      if (!widget.focusNode.hasFocus) {
        setState(() => _isEditing = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      transform: Matrix4.identity()..scale(_hasFocus ? 1.02 : 1.0),
      decoration: BoxDecoration(
        color: _hasFocus ? Colors.white : const Color(0xFF2A2A35),
        borderRadius: BorderRadius.circular(12),
        border: _hasFocus 
            ? Border.all(color: const Color(0xFF00d2ff), width: 3) 
            : Border.all(color: Colors.transparent, width: 2),
        boxShadow: _hasFocus 
            ? [BoxShadow(color: const Color(0xFF00d2ff).withOpacity(0.5), blurRadius: 15)] 
            : [],
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        obscureText: widget.isPassword,
        
        // LA CLÉ EST ICI : readOnly
        // Si readOnly est TRUE : On peut sélectionner le champ (focus) mais le clavier NE SORT PAS.
        // Si readOnly est FALSE : Le clavier sort.
        readOnly: !_isEditing, 
        
        // Quand on appuie sur OK (Tap)
        onTap: () {
          setState(() => _isEditing = true); // On active le mode écriture
          // On force l'affichage du clavier
          SystemChannels.textInput.invokeMethod('TextInput.show');
        },
        
        onSubmitted: (_) {
          // Quand on a fini d'écrire
          setState(() => _isEditing = false); // On repasse en mode navigation
          if (widget.nextFocus != null) {
            FocusScope.of(context).requestFocus(widget.nextFocus);
          }
        },

        style: TextStyle(color: _hasFocus ? Colors.black : Colors.white, fontSize: 18, fontWeight: FontWeight.w500),
        cursorColor: const Color(0xFF00d2ff),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          prefixIcon: Icon(widget.icon, color: _hasFocus ? const Color(0xFF00d2ff) : Colors.grey),
          hintText: widget.hint,
          hintStyle: TextStyle(color: _hasFocus ? Colors.grey[600] : Colors.grey.withOpacity(0.5)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        ),
      ),
    );
  }
}

class TVActionButton extends StatefulWidget {
  final String text;
  final VoidCallback onPressed;
  final FocusNode focusNode;

  const TVActionButton({super.key, required this.text, required this.onPressed, required this.focusNode});

  @override
  State<TVActionButton> createState() => _TVActionButtonState();
}

class _TVActionButtonState extends State<TVActionButton> {
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(() {
      if (mounted) setState(() => _hasFocus = widget.focusNode.hasFocus);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _hasFocus ? 1.05 : 1.0,
      duration: const Duration(milliseconds: 200),
      child: ElevatedButton(
        focusNode: widget.focusNode,
        onPressed: widget.onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _hasFocus ? Colors.white : const Color(0xFF00d2ff),
          foregroundColor: _hasFocus ? Colors.black : Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 20),
          elevation: _hasFocus ? 10 : 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: _hasFocus ? const BorderSide(color: Color(0xFF00d2ff), width: 3) : BorderSide.none,
          ),
        ),
        child: Text(
          widget.text,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 1),
        ),
      ),
    );
  }
}