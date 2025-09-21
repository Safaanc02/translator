import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:translator/translator.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:translatorrr/splash_screen.dart';
import 'dart:math' as math;  // ajoute en haut
import 'package:file_picker/file_picker.dart';
import 'dart:io';


void main() => runApp(const App());

class Lang {
  final String label; // UI
  final String trCode; // Google Translate
  final String sttLocale; // STT locale (iOS)
  final String ttsCode; // TTS locale (iOS)
  const Lang(this.label, this.trCode, this.sttLocale, this.ttsCode);
}

const langs = <Lang>[
  Lang('Français', 'fr', 'fr_FR', 'fr-FR'),
  Lang('English', 'en', 'en_US', 'en-US'),
  Lang('العربية', 'ar', 'ar_SA', 'ar-SA'),
  Lang('Español', 'es', 'es_ES', 'es-ES'),
  Lang('Deutsch', 'de', 'de_DE', 'de-DE'),
  Lang('Italiano', 'it', 'it_IT', 'it-IT'),
  Lang('Português', 'pt', 'pt_PT', 'pt-PT'),
  Lang('中文 (Mandarin)', 'zh-cn', 'zh_CN', 'zh-CN'),
  Lang('日本語 (Japanese)', 'ja', 'ja_JP', 'ja-JP'),
  Lang('한국어 (Korean)', 'ko', 'ko_KR', 'ko-KR'),
  Lang('Русский (Russian)', 'ru', 'ru_RU', 'ru-RU'),
  Lang('Türkçe (Turkish)', 'tr', 'tr_TR', 'tr-TR'),
];

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Speech Translator',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/home': (context) => const Home(),
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
      ],
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late stt.SpeechToText _speech;
  final _translator = GoogleTranslator();
  final _tts = FlutterTts();

  bool _available = false;
  bool _listening = false;

  String _recognized = '';
  String _translated = '';

  double _soundLevel = 0.0; // 👈 ajouté pour l’effet dictaphone

  Lang _from = langs.firstWhere((l) => l.trCode == 'en');
  Lang _to = langs.firstWhere((l) => l.trCode == 'fr');

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _initAll();
  }

  Future<void> _initAll() async {
    await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
      IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
      IosTextToSpeechAudioCategoryOptions.mixWithOthers,
    ], IosTextToSpeechAudioMode.defaultMode);
    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(true);

    _available = await _speech.initialize(
      onStatus: (s) {
        if (s == 'notListening' && _recognized.trim().isNotEmpty) {
          _translate();
        }
        setState(() => _listening = s == 'listening');
      },
      onError: (e) {
        debugPrint('STT error: $e');
        setState(() => _listening = false);
      },
    );
    setState(() {});
  }
    Future<void> _pickAudioFile() async {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'm4a', 'aac'], // formats autorisés
      );

      if (result != null && result.files.single.path != null) {
        File file = File(result.files.single.path!);
        debugPrint("🎵 Fichier audio sélectionné : ${file.path}");

        // 👉 tu peux maintenant l’envoyer à ton STT (Speech to Text)
        // ou le stocker/localiser
      } else {
        debugPrint("❌ Aucun fichier sélectionné");
      }
    }

  Future<void> _start() async {
    if (!_available) {
      _available = await _speech.initialize();
      if (!_available) return;
    }
    await _tts.stop(); // évite le conflit audio

    setState(() {
      _recognized = '';
      _translated = '';
      _listening = true;
    });

    await _speech.listen(
      localeId: _from.sttLocale,
      listenMode: stt.ListenMode.dictation,
      partialResults: true,
      onResult: _onResult,
      pauseFor: const Duration(seconds: 6),
      listenFor: const Duration(minutes: 1),
      onSoundLevelChange: (level) {
        setState(() => _soundLevel = level); // 👈 mise à jour du niveau sonore
      },
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    setState(() => _recognized = r.recognizedWords);
    if (r.finalResult) _translate();
  }

  Future<void> _stop() async {
    await _speech.stop();
    setState(() {
      _listening = false;
      _soundLevel = 0.0; // 👈 reset du cercle
    });
  }

  Future<void> _translate() async {
    if (_recognized.trim().isEmpty) return;
    final res = await _translator.translate(
      _recognized,
      from: _from.trCode,
      to: _to.trCode,
    );
    setState(() => _translated = res.text);
  }

  Future<void> _speak() async {
    if (_translated.trim().isEmpty) return;
    if (_listening) await _stop();
    await _tts.stop();
    await _tts.setLanguage(_to.ttsCode);
    await _tts.speak(_translated);
  }

  @override
  void dispose() {
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 149, 207, 205),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 149, 207, 205),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          "Translator",
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {},
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // LANG SELECTORS
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Lang>(
                        value: _from,
                        isExpanded: true,
                        items: langs
                            .map(
                              (l) => DropdownMenuItem(
                                value: l,
                                child: Text(l.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _from = v!),
                      ),
                    ),
                  ),
                  const Icon(Icons.swap_horiz, color: Colors.amber),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Lang>(
                        value: _to,
                        isExpanded: true,
                        items: langs
                            .map(
                              (l) => DropdownMenuItem(
                                value: l,
                                child: Text(l.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _to = v!),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Recognized Bloc
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.graphic_eq,
                    color: Colors.amber,
                    size: 40,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _recognized.isEmpty ? "..." : _recognized,
                    style: const TextStyle(color: Colors.white, fontSize: 18),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Translated Bloc
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  _translated.isEmpty ? "..." : _translated,
                  style: const TextStyle(fontSize: 18, color: Colors.black87),
                ),
              ),
            ),
            const SizedBox(height: 20),

           if (_listening)
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: math.max(60, 80 + _soundLevel * 2),
                  height: math.max(60, 80 + _soundLevel * 2),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.3),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.mic, color: Colors.red, size: 40),
                ),
              ),


            const SizedBox(height: 20),

            // Bottom Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ActionButton(
                  icon: Icons.upload_file,
                  label: "Importer",
                  color: Colors.purple,
                  onTap: _pickAudioFile,
                ),

                _ActionButton(
                  icon: _listening ? Icons.stop : Icons.mic,
                  label: _listening ? "Stop" : "Listen",
                  color: _listening ? Colors.red : Colors.green,
                  onTap: _listening ? _stop : _start,
                ),
                _ActionButton(
                  icon: Icons.translate,
                  label: "Translate",
                  color: Colors.amber.shade700,
                  onTap: _translate,
                ),
                _ActionButton(
                  icon: Icons.volume_up,
                  label: "Speak",
                  color: Colors.blue.shade600,
                  onTap: _speak,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
