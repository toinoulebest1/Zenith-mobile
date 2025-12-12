import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';

class ModernBackground extends StatefulWidget {
  const ModernBackground({super.key});

  @override
  State<ModernBackground> createState() => _ModernBackgroundState();
}

class _ModernBackgroundState extends State<ModernBackground> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Animation lente et infinie (10 secondes par cycle)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Couleurs de l'animation
    final color1 = const Color(0xFF00d2ff).withOpacity(0.4); // Cyan (Ta couleur)
    final color2 = const Color(0xFF7A00FF).withOpacity(0.3); // Violet Profond
    final color3 = const Color(0xFF050505); // Fond noir

    return Container(
      color: color3, // Fond de base
      child: Stack(
        children: [
          // BLOB 1 (Cyan) - Bouge en haut à gauche
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Positioned(
                top: -50 + (sin(_controller.value * 2 * pi) * 50),
                left: -50 + (cos(_controller.value * 2 * pi) * 50),
                child: Container(
                  width: 400,
                  height: 400,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color1,
                  ),
                ),
              );
            },
          ),
          
          // BLOB 2 (Violet) - Bouge en bas à droite
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Positioned(
                bottom: -100 + (cos(_controller.value * 2 * pi) * 60),
                right: -50 + (sin(_controller.value * 2 * pi) * 60),
                child: Container(
                  width: 500,
                  height: 500,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color2,
                  ),
                ),
              );
            },
          ),

          // FILTRE DE FLOU (C'est ça qui fait l'effet "Aurore")
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
              child: Container(color: Colors.transparent),
            ),
          ),
          
          // Léger voile noir pour garder le texte lisible
          Positioned.fill(
            child: Container(color: Colors.black.withOpacity(0.3)),
          ),
        ],
      ),
    );
  }
}