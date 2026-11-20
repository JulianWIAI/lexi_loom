// SPIKE: throwaway development screen — delete after Phase 4A decision
//
// Debug-only screen for measuring speech_to_text (platform recognizer)
// accuracy across all seven app languages. Accessible from the Settings
// developer section. Remove this file and its route after the Phase 4A
// spike report is recorded in docs/DECISIONS.md.
//
// Architecture position: spike/ layer — not part of the production feature set.
library;

import 'package:flutter/material.dart';

import '../services/platform_speech_recognition_service.dart';
import '../services/speech_recognition_service.dart';

/// Hardcoded test phrases per language for the Phase 4A accuracy measurement.
///
/// Ten phrases per language covering a range of lengths and phonetic patterns.
/// Language key is the BCP-47 short code used throughout the app.
const Map<String, List<String>> _testPhrases = {
  'en': [
    'hello world',
    'the cat sat on the mat',
    'I would like a coffee please',
    'how are you today',
    'the weather is nice',
    'open the window',
    'please turn off the light',
    'what time is it',
    'I need help',
    'good morning everyone',
  ],
  'de': [
    'hallo Welt',
    'die Katze sitzt auf der Matte',
    'ich hätte gerne einen Kaffee',
    'wie geht es Ihnen heute',
    'das Wetter ist schön',
    'bitte öffnen Sie das Fenster',
    'schalten Sie bitte das Licht aus',
    'wie spät ist es',
    'ich brauche Hilfe',
    'guten Morgen alle zusammen',
  ],
  'fr': [
    'bonjour le monde',
    'le chat est assis sur le tapis',
    'je voudrais un café',
    "comment allez-vous aujourd'hui",
    'le temps est beau',
    "ouvrez la fenêtre s'il vous plaît",
    'éteignez la lumière',
    'quelle heure est-il',
    "j'ai besoin d'aide",
    'bonjour tout le monde',
  ],
  'es': [
    'hola mundo',
    'el gato se sentó en la alfombra',
    'me gustaría un café por favor',
    'cómo estás hoy',
    'hace buen tiempo',
    'abre la ventana',
    'apaga la luz',
    'qué hora es',
    'necesito ayuda',
    'buenos días a todos',
  ],
  'nl': [
    'hallo wereld',
    'de kat zat op de mat',
    'ik wil graag een koffie',
    'hoe gaat het vandaag',
    'het weer is mooi',
    'open het raam',
    'doe het licht uit',
    'hoe laat is het',
    'ik heb hulp nodig',
    'goedemorgen iedereen',
  ],
  'it': [
    'ciao mondo',
    'il gatto sedeva sul tappeto',
    'vorrei un caffè per favore',
    'come stai oggi',
    'il tempo è bello',
    'apri la finestra',
    'spegni la luce',
    'che ore sono',
    'ho bisogno di aiuto',
    'buongiorno a tutti',
  ],
  'ja': [
    'こんにちは',
    'ねこはまっとにすわっています',
    'コーヒーをいただけますか',
    '今日はいかがですか',
    'いいお天気ですね',
    '窓を開けてください',
    '電気を消してください',
    '何時ですか',
    'お願いします',
    'おはようございます',
  ],
};

/// Result of one recognition attempt.
class _PhraseResult {
  /// Text returned by the recognizer (partial or final).
  String recognized = '';

  /// Wall-clock ms from startListening to the final result, or null if no
  /// final result has arrived yet.
  int? elapsedMs;

  /// True while the engine is actively listening for this phrase.
  bool isListening = false;
}

/// Spike screen for measuring speech_to_text accuracy across languages.
///
/// Shows a language dropdown, 10 test phrases with individual mic buttons,
/// and a recognized-text display with timing. All recognition is performed
/// by [PlatformSpeechRecognitionService].
class SpeechSpikeScreen extends StatefulWidget {
  /// Creates the speech spike screen.
  const SpeechSpikeScreen({super.key});

  @override
  State<SpeechSpikeScreen> createState() => _SpeechSpikeScreenState();
}

class _SpeechSpikeScreenState extends State<SpeechSpikeScreen> {
  /// Currently selected language BCP-47 code.
  String _selectedLang = 'en';

  /// Whether the selected language is available for recognition.
  bool _langAvailable = false;

  /// Results indexed by phrase position (0–9).
  final List<_PhraseResult> _results = List.generate(
    10,
    (_) => _PhraseResult(),
  );

  /// Index of the phrase currently being listened to, or null.
  int? _listeningIndex;

  /// Stopwatch for measuring recognition latency.
  final Stopwatch _sw = Stopwatch();

  // Use a direct instance instead of a provider — this is a spike.
  final SpeechRecognitionService _service = PlatformSpeechRecognitionService();

  @override
  void initState() {
    super.initState();
    _checkLanguage();
  }

  /// Checks whether [_selectedLang] is available on this device.
  Future<void> _checkLanguage() async {
    final bool available = await _service.isLanguageAvailable(_selectedLang);
    if (mounted) setState(() => _langAvailable = available);
  }

  /// Starts listening for phrase at [index].
  Future<void> _listen(int index) async {
    if (_listeningIndex != null) {
      // Cancel any in-progress recognition before starting a new one.
      await _service.cancel();
      if (mounted) {
        setState(() {
          _results[_listeningIndex!].isListening = false;
          _listeningIndex = null;
        });
      }
    }

    setState(() {
      _results[index].recognized = '';
      _results[index].elapsedMs = null;
      _results[index].isListening = true;
      _listeningIndex = index;
    });

    _sw
      ..reset()
      ..start();

    await _service.startListening(
      _selectedLang,
      onPartial: (SpeechResult r) {
        if (mounted && _listeningIndex == index) {
          setState(() => _results[index].recognized = r.text);
        }
      },
      onFinal: (SpeechResult r) {
        _sw.stop();
        if (mounted) {
          setState(() {
            _results[index].recognized = r.text;
            _results[index].elapsedMs = _sw.elapsedMilliseconds;
            _results[index].isListening = false;
            _listeningIndex = null;
          });
        }
      },
    );
  }

  /// Stops any in-progress recognition.
  Future<void> _stopCurrent() async {
    if (_listeningIndex == null) return;
    await _service.stopListening();
    if (mounted) {
      setState(() {
        _results[_listeningIndex!].isListening = false;
        _listeningIndex = null;
      });
    }
  }

  @override
  void dispose() {
    _service.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String> phrases = _testPhrases[_selectedLang] ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Speech Spike (4A)'),
        actions: [
          // Stop button to halt any in-progress recognition.
          if (_listeningIndex != null)
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined),
              tooltip: 'Stop listening',
              onPressed: _stopCurrent,
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Language picker ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Language',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedLang,
                        isDense: true,
                        items: [
                          for (final String lang in _testPhrases.keys)
                            DropdownMenuItem<String>(
                              value: lang,
                              child: Text(lang),
                            ),
                        ],
                        onChanged: (String? v) {
                          if (v != null) {
                            setState(() {
                              _selectedLang = v;
                              _langAvailable = false;
                              for (final _PhraseResult r in _results) {
                                r.recognized = '';
                                r.elapsedMs = null;
                                r.isListening = false;
                              }
                              _listeningIndex = null;
                            });
                            _checkLanguage();
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  _langAvailable ? Icons.check_circle : Icons.cancel_outlined,
                  color: _langAvailable
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                  semanticLabel:
                      _langAvailable ? 'Language available' : 'Language unavailable',
                ),
                const SizedBox(width: 4),
                Text(
                  _langAvailable ? 'Available' : 'Not available',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),

          if (!_langAvailable)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                'Install the "$_selectedLang" offline pack in system Settings → '
                'Language & Input → Offline speech recognition.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),

          const Divider(),

          // ── Phrase list ────────────────────────────────────────────────────
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: phrases.length,
              itemBuilder: (BuildContext context, int i) {
                final _PhraseResult result = _results[i];
                return _PhraseTile(
                  phrase: phrases[i],
                  result: result,
                  enabled: _langAvailable && _listeningIndex == null,
                  onMic: () => _listen(i),
                  onStop: result.isListening ? _stopCurrent : null,
                  theme: theme,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A single row showing the test phrase, a mic button, and recognition output.
class _PhraseTile extends StatelessWidget {
  const _PhraseTile({
    required this.phrase,
    required this.result,
    required this.enabled,
    required this.onMic,
    required this.theme,
    this.onStop,
  });

  final String phrase;
  final _PhraseResult result;

  /// True when the mic button should be active (language available, not busy).
  final bool enabled;
  final VoidCallback onMic;

  /// Non-null when this phrase is currently being listened to.
  final VoidCallback? onStop;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(phrase, style: theme.textTheme.bodyMedium),
      subtitle: result.recognized.isNotEmpty || result.isListening
          ? Text(
              result.isListening && result.recognized.isEmpty
                  ? '…'
                  : result.recognized,
              style: theme.textTheme.bodySmall?.copyWith(
                color: result.isListening
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Timing badge.
          if (result.elapsedMs != null)
            Text(
              '${result.elapsedMs} ms',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          const SizedBox(width: 4),
          // Mic / Stop button.
          result.isListening
              ? IconButton(
                  icon: const Icon(Icons.stop_circle),
                  color: theme.colorScheme.error,
                  tooltip: 'Stop',
                  onPressed: onStop,
                )
              : IconButton(
                  icon: const Icon(Icons.mic),
                  tooltip: 'Speak this phrase',
                  onPressed: enabled ? onMic : null,
                ),
        ],
      ),
    );
  }
}
