/// A-Z Browse screen for Lexi Loom.
///
/// Shows a searchable, paginated list of headwords for the current dictionary
/// language. A letter-index strip on the right enables fast scrolling. The
/// app bar contains a search field and a dictionary-language selector.
///
/// Paging uses keyset cursors (text_sort values) so deep pages are fast even
/// on 150k-row full packs. See docs/decisions-app.md for the rationale.
///
/// Architecture position: features/browse layer — routed to by [kRouteBrowse].
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/constants.dart';
import '../../core/empty_view.dart';
import '../../core/router.dart';
import '../../data/lemma_repository_provider.dart';
import '../../services/speech_model_manager_provider.dart';
import '../../services/vosk_plugin_adapter.dart';
import '../../services/vosk_speech_controller.dart';
import '../../services/vosk_speech_controller_provider.dart';
import '../../data/models/form_result.dart';
import '../../data/models/headword.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/repositories/lemma_repository.dart';
import '../../data/script_display_provider.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/speech_engine_selector.dart';
import '../word_detail/word_detail_args.dart';
import '../word_detail/script_mode_pill.dart';
import 'headword_tile.dart';
import 'letter_rail.dart';
import 'shelf_providers.dart';

// packManagerProvider is used in _showLangPicker via ref.read.

/// Number of headwords fetched per page.
const int _kPageSize = 50;

/// Maximum search results shown in the search dropdown list.
const int _kSearchLimit = 20;

/// Debounce delay before firing the FTS5 search query (milliseconds).
const int _kDebounceMsec = 150;

/// Full A-Z browse screen with search, paging, and letter-index strip.
class BrowseScreen extends ConsumerStatefulWidget {
  /// Creates the browse screen.
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  // ── Search state ────────────────────────────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  /// Debounced search query. Updated 150 ms after the user stops typing.
  String _searchQuery = '';

  Timer? _debounce;

  // ── Paged list state ────────────────────────────────────────────────────────
  /// Accumulated headword pages. Appended to as the user scrolls.
  final List<Headword> _pageData = [];

  /// Keyset cursor: text_sort of the last item loaded, null = first page.
  String? _afterKey;

  /// True when there are more pages to load.
  bool _hasMore = true;

  /// True while a page load is in progress.
  bool _isLoadingMore = false;
  int _loadGeneration = 0;

  final ScrollController _scrollController = ScrollController();

  // ── Letter index state ──────────────────────────────────────────────────────
  /// Map from letter → first text_sort key starting with that letter.
  Map<String, String> _letterIndex = {};

  /// Map from letter → distinct headword count; loaded after the first page.
  Map<String, int> _letterCounts = {};

  /// The letter of the first visible headword; used to highlight the rail.
  String? _activeLetter;

  // ── Mic / speech-recognition state ─────────────────────────────────────────
  /// True while any speech engine is actively listening.
  bool _micListening = false;

  /// The engine currently listening; null when not listening.
  ///
  /// Used to show the OFFLINE/ONLINE badge on the mic button.
  SpeechEngine? _activeEngine;

  /// True when the platform STT engine is initialized and available.
  bool _platformSttReady = false;

  /// Set of language codes the platform engine reports as supported.
  final Set<String> _platformSttLangs = {};

  /// Lazy platform STT instance; created on first mic tap.
  SpeechToText? _platformStt;

  /// Active Vosk handle when Vosk is listening; null otherwise.
  VoskServiceHandle? _voskHandle;

  /// Subscription to Vosk partial-result stream.
  StreamSubscription<String>? _voskPartialSub;

  /// Subscription to Vosk final-result stream.
  StreamSubscription<String>? _voskResultSub;

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Check platform STT availability in the background so the mic button
    // can show the right state without blocking the initial render.
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPlatformStt());
  }

  @override
  void dispose() {
    _voskPartialSub?.cancel();
    _voskResultSub?.cancel();
    _platformStt?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _debounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  // ── Platform STT probe ─────────────────────────────────────────────────────

  /// Silently initialises [SpeechToText] once to discover which language codes
  /// the on-device engine supports.  Used only to decide mic-button state.
  Future<void> _initPlatformStt() async {
    final SpeechToText stt = SpeechToText();
    final bool ok = await stt.initialize(onError: (_) {});
    if (!mounted) return;
    if (ok) {
      final List<LocaleName> locales = await stt.locales();
      if (!mounted) return;
      setState(() {
        _platformSttReady = true;
        _platformSttLangs.addAll(
          locales.map((LocaleName l) => l.localeId.split('-').first),
        );
      });
    }
  }

  // ── Mic helpers ────────────────────────────────────────────────────────────

  /// True when the Vosk model for [lang] is downloaded and ready.
  bool _voskReady(String lang) =>
      ref.read(speechModelManagerProvider.notifier).isReady(lang);

  // ── Mic start / stop ───────────────────────────────────────────────────────

  /// Starts speech recognition using the policy from [SpeechEngineSelector].
  ///
  /// Engine order: (a) Vosk if model is downloaded, (b) platform if the user
  /// has enabled online speech AND the platform engine knows the language,
  /// (c) disabled (button is never tapped when [SpeechEngine.none]).
  Future<void> _startListening() async {
    final String lang = ref.read(dictLanguageProvider).asData?.value ?? 'en';
    final bool allowOnline =
        ref.read(allowOnlineSpeechProvider).asData?.value ?? false;
    final SpeechEngine engine = const SpeechEngineSelector().select(
      voskReady: _voskReady(lang),
      allowOnline: allowOnline,
      platformSupportsLang:
          _platformSttReady && _platformSttLangs.contains(lang),
    );
    if (engine == SpeechEngine.vosk) {
      await _startVoskListening(lang);
    } else if (engine == SpeechEngine.platform) {
      await _startPlatformListening(lang);
    }
    // SpeechEngine.none: button is disabled, so this branch is never reached.
  }

  Future<void> _startVoskListening(String lang) async {
    final String? path = await ref
        .read(speechModelManagerProvider.notifier)
        .modelPath(lang);
    if (path == null || !mounted) return;

    setState(() {
      _micListening = true;
      _activeEngine = SpeechEngine.vosk;
    });

    try {
      final VoskSpeechController ctrl = ref.read(voskSpeechControllerProvider);
      final VoskServiceHandle handle = await ctrl.loadModel(path, lang);
      _voskHandle = handle;

      // Show partial results live in the search field.
      _voskPartialSub = handle.onPartial().listen((String json) {
        final String partial = _extractVoskText(json, 'partial');
        if (mounted && partial.isNotEmpty) {
          _searchController.text = partial;
        }
      });

      // On final result: commit the text and trigger search.
      _voskResultSub = handle.onResult().listen((String json) {
        final String text = _extractVoskText(json, 'text');
        if (mounted) {
          _searchController.text = text;
          setState(() {
            _searchQuery = text;
            _micListening = false;
            _activeEngine = null;
          });
          _voskHandle = null;
          if (text.isNotEmpty) _onSearchChanged(text);
        }
      });

      await handle.start();
    } catch (_) {
      if (mounted) {
        setState(() {
          _micListening = false;
          _activeEngine = null;
        });
      }
    }
  }

  Future<void> _startPlatformListening(String lang) async {
    _platformStt ??= SpeechToText();
    final bool ok = await _platformStt!.initialize(onError: (_) {});
    if (!ok || !mounted) return;

    setState(() {
      _micListening = true;
      _activeEngine = SpeechEngine.platform;
    });

    await _platformStt!.listen(
      onResult: (result) {
        if (!mounted) return;
        // Update the search field with every partial/final result.
        _searchController.text = result.recognizedWords;
        if (result.finalResult) {
          final String text = result.recognizedWords;
          setState(() {
            _searchQuery = text;
            _micListening = false;
            _activeEngine = null;
          });
          if (text.isNotEmpty) _onSearchChanged(text);
        }
      },
      listenOptions: SpeechListenOptions(
        localeId: lang,
        listenFor: const Duration(seconds: 10),
      ),
    );
  }

  /// Stops any active recognition session.
  Future<void> _stopListening() async {
    final VoskServiceHandle? h = _voskHandle;
    if (h != null) {
      await _voskPartialSub?.cancel();
      await _voskResultSub?.cancel();
      _voskPartialSub = null;
      _voskResultSub = null;
      await h.stop();
      _voskHandle = null;
    } else {
      await _platformStt?.stop();
    }
    if (mounted) {
      setState(() {
        _micListening = false;
        _activeEngine = null;
      });
    }
  }

  /// Parses a Vosk JSON result string and returns the value for [key].
  String _extractVoskText(String json, String key) {
    try {
      final dynamic decoded = jsonDecode(json);
      if (decoded is Map) return (decoded[key] as String?) ?? '';
    } catch (_) {}
    return '';
  }

  // ── Scroll listener for infinite pagination ─────────────────────────────────

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final double max = _scrollController.position.maxScrollExtent;
    final double current = _scrollController.offset;
    // Trigger next page load when the user has scrolled past 80% of the list.
    if (current >= max * 0.8 && _hasMore && !_isLoadingMore) {
      _loadNextPage();
    }
    // Update the active letter for the rail highlight.
    _updateActiveLetter(current);
  }

  /// Updates [_activeLetter] to match the first letter currently visible.
  ///
  /// Estimates the visible index from the scroll offset and tile height (56 dp).
  void _updateActiveLetter(double offset) {
    if (_pageData.isEmpty || _letterIndex.isEmpty) return;
    final int visibleIndex = (offset / 56.0).floor().clamp(
      0,
      _pageData.length - 1,
    );
    final String sortKey = _pageData[visibleIndex].textSort;
    if (sortKey.isEmpty) return;
    final String letter = String.fromCharCode(sortKey.runes.first);
    if (letter != _activeLetter) {
      setState(() => _activeLetter = letter);
    }
  }

  // ── Data loading ────────────────────────────────────────────────────────────

  /// Loads the first page, discarding any previously loaded data.
  ///
  /// Called when the dict language, vocab mode, or the pack manager changes.
  /// The first page, letter index, and letter counts are fetched concurrently
  /// so the rail appears as soon as all three complete (typically one frame
  /// after the list renders its first items).
  Future<void> _resetAndLoad(LemmaRepository repo, bool coreOnly) async {
    if (!mounted) return;
    final int generation = ++_loadGeneration;
    setState(() {
      _pageData.clear();
      _afterKey = null;
      _hasMore = true;
      _isLoadingMore = false;
      _letterCounts = {};
      _letterIndex = {};
      _activeLetter = null;
    });
    // Run the three independent queries in parallel: first page, letter index,
    // and per-letter word counts.  Future.wait preserves order so we can
    // unpack the results by index.
    final results = await Future.wait([
      _loadNextPage(repo: repo, coreOnly: coreOnly),
      repo.letterIndex(coreOnly: coreOnly),
      repo.letterCounts(coreOnly: coreOnly),
    ]);
    final Map<String, String> idx = results[1] as Map<String, String>;
    final Map<String, int> counts = results[2] as Map<String, int>;
    if (mounted && generation == _loadGeneration) {
      setState(() {
        _letterIndex = idx;
        _letterCounts = counts;
      });
    }
  }

  /// Appends the next page of headwords to [_pageData].
  Future<void> _loadNextPage({LemmaRepository? repo, bool? coreOnly}) async {
    if (!_hasMore || _isLoadingMore) return;

    // Resolve repo and coreOnly from the current provider state if not passed.
    final String dictLang =
        ref.read(dictLanguageProvider).asData?.value ?? 'en';
    final LemmaRepository? resolvedRepo =
        repo ?? ref.read(lemmaRepositoryProvider(dictLang));
    if (resolvedRepo == null) return;

    final String vocabMode =
        ref.read(vocabModeProvider).asData?.value ?? 'core';
    final bool resolvedCoreOnly = coreOnly ?? (vocabMode == 'core');

    final int generation = _loadGeneration;
    setState(() => _isLoadingMore = true);

    final List<Headword> page = await resolvedRepo.listHeadwords(
      coreOnly: resolvedCoreOnly,
      afterKey: _afterKey,
      limit: _kPageSize,
    );

    if (!mounted || generation != _loadGeneration) return;
    setState(() {
      _pageData.addAll(page);
      _afterKey = page.isNotEmpty ? page.last.textSort : _afterKey;
      _hasMore = page.length == _kPageSize;
      _isLoadingMore = false;
    });
  }

  // ── Search ──────────────────────────────────────────────────────────────────

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: _kDebounceMsec), () {
      if (mounted) setState(() => _searchQuery = value.trim());
    });
  }

  // ── Letter strip ────────────────────────────────────────────────────────────

  Future<void> _onLetterSelected(String letter) async {
    final String? firstKey = _letterIndex[letter];
    if (firstKey == null) return;
    final String lang = ref.read(dictLanguageProvider).asData?.value ?? 'en';
    final LemmaRepository? repo = ref.read(lemmaRepositoryProvider(lang));
    if (repo == null) return;
    final bool coreOnly =
        (ref.read(vocabModeProvider).asData?.value ?? kVocabModeCore) ==
        kVocabModeCore;
    final int generation = ++_loadGeneration;
    _searchFocus.unfocus();
    setState(() {
      _pageData.clear();
      _afterKey = null;
      _hasMore = false;
      _isLoadingMore = true;
      _activeLetter = letter;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    final page = await repo.listHeadwords(
      coreOnly: coreOnly,
      startKey: firstKey,
      limit: _kPageSize,
    );
    if (!mounted || generation != _loadGeneration) return;
    setState(() {
      _pageData.addAll(page);
      _afterKey = page.isEmpty ? null : page.last.textSort;
      _hasMore = page.length == _kPageSize;
      _isLoadingMore = false;
      _activeLetter = letter;
    });
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    // Watch dict language — rebuild and reload when it changes.
    final AsyncValue<String> dictLangAsync = ref.watch(dictLanguageProvider);
    final String dictLang = dictLangAsync.asData?.value ?? 'en';

    final AsyncValue<String> vocabModeAsync = ref.watch(vocabModeProvider);
    final String vocabMode = vocabModeAsync.asData?.value ?? 'core';
    final bool coreOnly = vocabMode == 'core';

    final LemmaRepository? repo = ref.watch(lemmaRepositoryProvider(dictLang));

    // Reload when the dictionary language changes.
    // dictLanguageProvider fires immediately on change, so we can read the new
    // repo synchronously (it is already cached when the user taps a language).
    // The lemmaRepository listener below is a fallback for the first-load case
    // and for the rare case where the new lang's pack loads asynchronously.
    ref.listen<AsyncValue<String>>(dictLanguageProvider, (prev, next) {
      final String newLang = next.asData?.value ?? 'en';
      if (prev?.asData?.value == newLang) return; // unchanged
      final LemmaRepository? newRepo = ref.read(
        lemmaRepositoryProvider(newLang),
      );
      if (newRepo != null) {
        _resetAndLoad(
          newRepo,
          ref.read(vocabModeProvider).asData?.value == kVocabModeCore,
        );
      }
      // If newRepo is null the pack is still loading; the listener below fires
      // once it becomes available.
    });

    // Fallback: fires when the current lang's pack finishes loading (prev==null
    // means first availability).  Also covers the initial empty-page load.
    ref.listen<LemmaRepository?>(lemmaRepositoryProvider(dictLang), (
      prev,
      next,
    ) {
      if (next != null && prev == null) _resetAndLoad(next, coreOnly);
    });

    ref.listen<AsyncValue<String>>(vocabModeProvider, (prev, next) {
      if (repo != null) {
        _resetAndLoad(repo, next.asData?.value == kVocabModeCore);
      }
    });

    // Watch speech model status so the mic button updates when a model finishes
    // downloading without requiring a manual refresh.
    final bool voskReady =
        ref.watch(speechModelManagerProvider)[dictLang]?.isReady ?? false;
    final bool allowOnline =
        ref.watch(allowOnlineSpeechProvider).asData?.value ?? false;
    final SpeechEngine selectedEngine = const SpeechEngineSelector().select(
      voskReady: voskReady,
      allowOnline: allowOnline,
      platformSupportsLang:
          _platformSttReady && _platformSttLangs.contains(dictLang),
    );
    final bool micEnabled = selectedEngine != SpeechEngine.none;

    // Initial load: when _pageData is empty and a repo is available.
    if (_pageData.isEmpty && repo != null && !_isLoadingMore && _hasMore) {
      // Schedule after first build to avoid calling setState during build.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _resetAndLoad(repo, coreOnly),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: TextField(
          controller: _searchController,
          focusNode: _searchFocus,
          textInputAction: TextInputAction.search,
          onTapOutside: (_) => _searchFocus.unfocus(),
          onSubmitted: (value) {
            _debounce?.cancel();
            setState(() => _searchQuery = value.trim());
            _searchFocus.unfocus();
          },
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear search',
                    onPressed: () {
                      _debounce?.cancel();
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                      _searchFocus.unfocus();
                    },
                  )
                : _micListening
                // Show OFFLINE/ONLINE badge while listening.
                ? Badge(
                    label: Text(
                      _activeEngine == SpeechEngine.vosk
                          ? l10n.micListeningOffline
                          : l10n.micListeningOnline,
                      style: const TextStyle(fontSize: 9),
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.mic_none,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      tooltip: 'Stop listening',
                      onPressed: _stopListening,
                    ),
                  )
                : Tooltip(
                    message: micEnabled
                        ? 'Search by voice'
                        : l10n.micUnavailableHint,
                    child: IconButton(
                      icon: Icon(micEnabled ? Icons.mic : Icons.mic_off),
                      onPressed: micEnabled ? _startListening : null,
                    ),
                  ),
          ),
        ),
        actions: [
          if (const {'ja', 'zh', 'ko', 'vi', 'ru'}.contains(dictLang))
            const Padding(
              padding: EdgeInsets.only(right: 2),
              child: ScriptModePill(),
            ),
          // Dictionary-language selector button.
          Tooltip(
            message: l10n.browseSelectDictLang,
            child: TextButton(
              onPressed: () => _showLangPicker(context, dictLang),
              child: Text(
                dictLang.toUpperCase(),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Letter rail (top, hidden during search) ───────────────────────
          if (_searchQuery.isEmpty && _letterIndex.isNotEmpty)
            LetterRail(
              letters: _letterIndex.keys.toList(),
              onLetterSelected: _onLetterSelected,
              activeLetter: _activeLetter,
              letterCounts: _letterCounts.isNotEmpty ? _letterCounts : null,
            ),

          // ── List area ───────────────────────────────────────────────────────
          Expanded(
            child: _searchQuery.isEmpty
                ? _PagedList(
                    pageData: _pageData,
                    isLoadingMore: _isLoadingMore,
                    scrollController: _scrollController,
                    dictLang: dictLang,
                    savedTexts:
                        ref
                            .watch(savedHeadwordTextsProvider(dictLang))
                            .asData
                            ?.value ??
                        const {},
                    masteredTexts:
                        ref
                            .watch(masteredHeadwordTextsProvider(dictLang))
                            .asData
                            ?.value ??
                        const {},
                    seenTexts:
                        ref
                            .watch(seenHeadwordTextsProvider(dictLang))
                            .asData
                            ?.value ??
                        const {},
                  )
                : _SearchResultsList(
                    query: _searchQuery,
                    coreOnly: coreOnly,
                    repo: repo,
                    dictLang: dictLang,
                  ),
          ),
        ],
      ),
    );
  }

  // ── Dict-lang picker ────────────────────────────────────────────────────────

  void _showLangPicker(BuildContext context, String currentLang) {
    final pm = ref.read(packManagerProvider);
    final langs = pm.asData?.value.availableLanguages ?? const [];

    showModalBottomSheet<void>(
      context: context,
      // isScrollControlled lets the sheet grow up to the full screen height so
      // the ConstrainedBox below can cap it at 75 % and still show all languages
      // (8+) without overflowing on a 360 × 640 dp phone.
      isScrollControlled: true,
      builder: (ctx) {
        final double maxH = MediaQuery.of(ctx).size.height * 0.75;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    AppLocalizations.of(context)!.browseSelectDictLang,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Divider(),
                // Flexible + ListView so the list scrolls when it exceeds the
                // remaining height instead of overflowing out of the sheet.
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final lang in langs)
                        ListTile(
                          title: Text('${lang.nameEn} (${lang.nameNative})'),
                          trailing: lang.code == currentLang
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () {
                            ref
                                .read(dictLanguageProvider.notifier)
                                .set(lang.code);
                            Navigator.of(ctx).pop();
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── Vocabulary long-press helper ───────────────────────────────────────────────

/// Shows a bottom sheet with an "Add to vocabulary" action for [hw].
///
/// Called from both the paged A-Z list and the search-results list when the
/// user long-presses a non-English headword tile.
void _showAddToVocabSheet(
  BuildContext context,
  WidgetRef ref,
  Headword hw,
  String dictLang,
) {
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) => SafeArea(
      child: ListTile(
        leading: const Icon(Icons.bookmark_add_outlined),
        title: Text('Add "${hw.text}" to vocabulary'),
        onTap: () async {
          Navigator.of(sheetCtx).pop();
          await ref
              .read(vocabRepositoryProvider)
              .add(language: dictLang, headwordText: hw.text, englishGloss: '');
          if (context.mounted) {
            final l10n = AppLocalizations.of(context)!;
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(l10n.vocabAdded),
                duration: const Duration(seconds: 4),
                behavior: SnackBarBehavior.floating,
                action: SnackBarAction(
                  label: l10n.vocabUndo,
                  onPressed: () => ref
                      .read(vocabRepositoryProvider)
                      .removeByKey(dictLang, hw.text, ''),
                ),
              ),
            );
          }
        },
      ),
    ),
  );
}

// ── Paged A-Z list ─────────────────────────────────────────────────────────────

/// A sealed type for items in the augmented list that includes section headers.
sealed class _ListItem {}

/// A letter section header item.
final class _HeaderItem extends _ListItem {
  _HeaderItem(this.letter);
  final String letter;
}

/// A headword data item.
final class _WordItem extends _ListItem {
  _WordItem(this.headword);
  final Headword headword;
}

/// [ListView.builder] showing the accumulated [pageData] pages with letter
/// section headers inserted between first-letter groups.
class _PagedList extends ConsumerWidget {
  const _PagedList({
    required this.pageData,
    required this.isLoadingMore,
    required this.scrollController,
    required this.dictLang,
    required this.savedTexts,
    required this.masteredTexts,
    required this.seenTexts,
  });

  final List<Headword> pageData;
  final bool isLoadingMore;
  final ScrollController scrollController;
  final String dictLang;

  /// Set of headword texts the user has saved to vocabulary.
  final Set<String> savedTexts;

  /// Set of headword texts the user has fully mastered.
  final Set<String> masteredTexts;

  /// Set of headword texts the user has viewed (seen).
  final Set<String> seenTexts;

  /// Builds the status for [hw] from the saved / mastered / seen sets.
  HeadwordStatus _status(Headword hw) {
    if (masteredTexts.contains(hw.text)) return HeadwordStatus.mastered;
    if (savedTexts.contains(hw.text)) return HeadwordStatus.saved;
    if (seenTexts.contains(hw.text)) return HeadwordStatus.seen;
    return HeadwordStatus.none;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pageData.isEmpty && !isLoadingMore) {
      return EmptyView(
        icon: Icons.menu_book_outlined,
        message: AppLocalizations.of(context)!.browseNoWords,
      );
    }

    final String scriptMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    // Build an augmented list that inserts a header whenever the first letter
    // of text_sort changes.  This gives visible section breaks in the list.
    final List<_ListItem> items = [];
    String? currentLetter;
    for (final Headword hw in pageData) {
      final String letter = hw.textSort.isNotEmpty
          ? String.fromCharCode(hw.textSort.runes.first)
          : '';
      if (letter != currentLetter) {
        items.add(_HeaderItem(letter.toUpperCase()));
        currentLetter = letter;
      }
      items.add(_WordItem(hw));
    }

    final int itemCount = items.length + (isLoadingMore ? 1 : 0);

    return ListView.builder(
      controller: scrollController,
      itemCount: itemCount,
      itemBuilder: (ctx, index) {
        if (index >= items.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final _ListItem item = items[index];
        return switch (item) {
          _HeaderItem(:final letter) => _LetterSectionHeader(letter: letter),
          _WordItem(:final headword) => HeadwordTile(
            headword: headword,
            dictLang: dictLang,
            status: _status(headword),
            scriptDisplayMode: scriptMode,
            // push (not go) so browse state is kept when user presses Back.
            onTap: () => ctx.pushNamed(
              kRouteWordDetail,
              extra: WordDetailArgs(text: headword.text, dictLang: dictLang),
            ),
            // Swipe-right adds to vocabulary (English excluded — it is the
            // gloss language, not a learning target).
            onSwipeAdd: dictLang == 'en'
                ? null
                : () => _showAddToVocabSheet(ctx, ref, headword, dictLang),
          ),
        };
      },
    );
  }
}

// ── Letter section header ─────────────────────────────────────────────────────

/// A thin divider row showing a letter label between A-Z groups.
class _LetterSectionHeader extends StatelessWidget {
  const _LetterSectionHeader({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      color: colors.surfaceContainerLow,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Text(
        letter,
        style: textTheme.labelMedium?.copyWith(
          color: colors.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

// ── Search results list ────────────────────────────────────────────────────────

/// Holds the combined result of a parallel headword + form search.
class _SearchPair {
  const _SearchPair(this.headwords, this.forms);

  final List<Headword> headwords;
  final List<FormResult> forms;
}

/// A [FutureBuilder] list that shows form-index ("form of X") results first,
/// then direct headword matches below a divider.
///
/// Both queries run in parallel. Form results are listed first because the
/// user's typed input is often an inflected form rather than a headword. When
/// an unrelated homograph headword exists (e.g. Dutch "kan" noun vs the verb
/// form "kan" of "kunnen"), both are shown without suppression — the form
/// result appears first so inflected-form lookups are immediately visible.
/// Extends [ConsumerWidget] to access [vocabRepositoryProvider] for the
/// long-press "Add to vocabulary" action on search results.
class _SearchResultsList extends ConsumerWidget {
  const _SearchResultsList({
    required this.query,
    required this.coreOnly,
    required this.repo,
    required this.dictLang,
  });

  final String query;
  final bool coreOnly;
  final LemmaRepository? repo;
  final String dictLang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (repo == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final String scriptMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    // Run headword and form searches in parallel; combine into _SearchPair.
    final Future<_SearchPair> combined =
        Future.wait([
          repo!.searchHeadwords(
            query: query,
            coreOnly: coreOnly,
            limit: _kSearchLimit,
          ),
          repo!.searchForms(query: query, limit: _kSearchLimit),
        ]).then(
          (r) => _SearchPair(r[0] as List<Headword>, r[1] as List<FormResult>),
        );

    return FutureBuilder<_SearchPair>(
      future: combined,
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final _SearchPair pair = snap.data ?? const _SearchPair([], []);

        // No suppression: when a surface form is also a headword (homograph),
        // both results are shown. The form result comes first so inflected-form
        // lookups are immediately visible at the top of the list.
        final List<FormResult> forms = pair.forms;

        if (pair.headwords.isEmpty && forms.isEmpty) {
          return EmptyView(
            icon: Icons.search_off,
            message: AppLocalizations.of(context)!.browseNoResults(query),
          );
        }

        // Build a flat list: form-of tiles first, optional divider + header,
        // then headword tiles. Forms come first because users typically type
        // inflected forms rather than base forms.
        final int formCount = forms.length;
        final bool hasBoth = formCount > 0 && pair.headwords.isNotEmpty;
        // Extra slots: 1 divider + 1 "Direct matches" label when both present.
        final int extraSlots = hasBoth ? 2 : 0;
        final int itemCount = formCount + extraSlots + pair.headwords.length;

        return ListView.builder(
          itemCount: itemCount,
          itemBuilder: (c, i) {
            // 1. Form-of results first.
            if (i < formCount) {
              return _FormOfTile(result: forms[i], dictLang: dictLang);
            }
            // 2. Separator and label between forms and headwords.
            if (hasBoth) {
              if (i == formCount) return const Divider();
              if (i == formCount + 1) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Text(
                    'Direct matches',
                    style: Theme.of(c).textTheme.labelSmall?.copyWith(
                      color: Theme.of(c).colorScheme.onSurfaceVariant,
                      letterSpacing: 0.8,
                    ),
                  ),
                );
              }
            }
            // 3. Headword results.
            final int hwIndex = i - formCount - extraSlots;
            final Headword hw = pair.headwords[hwIndex];
            return HeadwordTile(
              headword: hw,
              dictLang: dictLang,
              scriptDisplayMode: scriptMode,
              onTap: () => context.pushNamed(
                kRouteWordDetail,
                extra: WordDetailArgs(text: hw.text, dictLang: dictLang),
              ),
              onSwipeAdd: dictLang == 'en'
                  ? null
                  : () => _showAddToVocabSheet(context, ref, hw, dictLang),
            );
          },
        );
      },
    );
  }
}

// ── Form-of tile ───────────────────────────────────────────────────────────────

/// List tile showing one [FormResult] as "form → lemma (pos · features)".
///
/// Tapping navigates to the word detail screen for the target headword lemma,
/// since that is where the user would find the full definition.
class _FormOfTile extends StatelessWidget {
  const _FormOfTile({required this.result, required this.dictLang});

  final FormResult result;
  final String dictLang;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    // Build the subtitle: "verb · past tense" or just "verb".
    final String subtitle = result.features != null
        ? '${result.pos} · ${result.features}'
        : result.pos;

    return ListTile(
      leading: Icon(
        Icons.arrow_forward,
        size: 18,
        color: colors.onSurfaceVariant,
      ),
      title: Row(
        children: [
          Text(result.form, style: textTheme.bodyMedium),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_right_alt,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
          ),
          Text(
            result.lemmaText,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
      subtitle: Text(subtitle, style: textTheme.bodySmall),
      onTap: () => context.pushNamed(
        kRouteWordDetail,
        extra: WordDetailArgs(text: result.lemmaText, dictLang: dictLang),
      ),
    );
  }
}
