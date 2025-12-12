import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'audio_manager.dart';

class AudioFXSheet extends StatefulWidget {
  const AudioFXSheet({super.key});

  @override
  State<AudioFXSheet> createState() => _AudioFXSheetState();
}

class _AudioFXSheetState extends State<AudioFXSheet> {
  final AudioManager _audio = AudioManager();
  
  // Fréquences comme sur votre site : 60Hz, 230Hz, 910Hz, 4kHz, 14kHz
  final List<int> _frequencies = [60, 230, 910, 4000, 14000];
  final Map<int, String> _freqLabels = {
    60: '60Hz', 230: '230Hz', 910: '910Hz', 4000: '4kHz', 14000: '14kHz'
  };

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00d2ff);

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: const Color(0xFF14141E).withOpacity(0.95),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.1))),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 50)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Audio FX", style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              )
            ],
          ),
          const SizedBox(height: 20),

          // --- CROSSFADE ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("DURÉE CROSSFADE", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
              Text("${_audio.crossfadeDuration.toStringAsFixed(1)}s", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryColor)),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: primaryColor,
              inactiveTrackColor: Colors.grey[800],
              thumbColor: Colors.white,
              overlayColor: primaryColor.withOpacity(0.2),
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            ),
            child: Slider(
              value: _audio.crossfadeDuration,
              min: 0,
              max: 12,
              divisions: 12,
              onChanged: (val) {
                setState(() {
                  _audio.setCrossfade(val);
                });
              },
            ),
          ),

          const SizedBox(height: 30),

          // --- ÉGALISEUR 5 BANDES ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("ÉGALISEUR", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton(
                onPressed: () {
                  setState(() { _audio.resetEqualizer(); });
                },
                child: const Text("Réinitialiser", style: TextStyle(color: primaryColor, fontSize: 12)),
              )
            ],
          ),
          const SizedBox(height: 15),
          
          SizedBox(
            height: 200,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _frequencies.asMap().entries.map((entry) {
                final index = entry.key;
                final freq = entry.value;
                final gain = _audio.eqGains[index] ?? 0.0;

                return Column(
                  children: [
                    Expanded(
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: primaryColor,
                            inactiveTrackColor: Colors.grey[800],
                            thumbColor: Colors.white,
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          ),
                          child: Slider(
                            value: gain,
                            min: -15, // Gain min (dB)
                            max: 15,  // Gain max (dB)
                            onChanged: (val) {
                              setState(() {
                                _audio.setEqBand(index, val);
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(_freqLabels[freq]!, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}