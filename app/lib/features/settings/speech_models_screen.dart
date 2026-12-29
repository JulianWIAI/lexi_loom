/// Settings screen for managing downloaded Vosk speech-recognition models.
///
/// Shows every language in [kVoskModelCatalog] with its download status,
/// disk size, and a download/cancel/delete action button.  Reuses the
/// [SpeechModelManagerNotifier] that the Browse-screen mic button also
/// watches, so status updates are reflected in both places.
///
/// Architecture position: features/settings layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/speech_model_manager.dart';
import '../../services/speech_model_manager_provider.dart';
import '../../services/speech_model_status.dart';

/// Full list of language codes shown in this screen, in display order.
const List<String> _kAllLangs = [
  'en',
  'de',
  'es',
  'fr',
  'nl',
  'it',
  'ja',
  'zh',
  'ko',
  'vi',
  'ru',
];

/// Human-readable language names (for display only; not from ARB to keep it
/// self-contained and avoid duplicate keys).
const Map<String, String> _kLangNames = {
  'en': 'English',
  'de': 'German',
  'es': 'Spanish',
  'fr': 'French',
  'nl': 'Dutch',
  'it': 'Italian',
  'ja': 'Japanese',
  'zh': 'Chinese',
  'ko': 'Korean',
  'vi': 'Vietnamese',
  'ru': 'Russian',
};

/// Speech model manager settings screen.
class SpeechModelsScreen extends ConsumerWidget {
  /// Creates the speech models settings screen.
  const SpeechModelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, SpeechModelStatus> models = ref.watch(
      speechModelManagerProvider,
    );
    final SpeechModelManagerNotifier notifier = ref.read(
      speechModelManagerProvider.notifier,
    );
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.speechModelsTitle)),
      body: ListView.separated(
        itemCount: _kAllLangs.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (BuildContext context, int index) {
          final String lang = _kAllLangs[index];
          final SpeechModelStatus? status = models[lang];
          return _ModelTile(
            lang: lang,
            langName: _kLangNames[lang] ?? lang.toUpperCase(),
            status: status,
            theme: theme,
            l10n: l10n,
            onDownload: () => notifier.download(lang),
            onCancel: () => notifier.cancel(lang),
            onDelete: () => notifier.delete(lang),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tile widget
// ---------------------------------------------------------------------------

/// List tile for one language's model status.
class _ModelTile extends StatelessWidget {
  const _ModelTile({
    required this.lang,
    required this.langName,
    required this.status,
    required this.theme,
    required this.l10n,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
  });

  final String lang;
  final String langName;
  final SpeechModelStatus? status;
  final ThemeData theme;
  final AppLocalizations l10n;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    if (status == null || status!.stage == SpeechModelStage.noModel) {
      return ListTile(
        leading: _LangAvatar(lang: lang, theme: theme),
        title: Text(langName),
        subtitle: Text(l10n.speechModelNoOffline),
        trailing: const Icon(Icons.block_outlined, size: 20),
      );
    }

    final SpeechModelStatus s = status!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: _LangAvatar(lang: lang, theme: theme),
          title: Text(langName),
          subtitle: _subtitle(s),
          trailing: _actionButton(s),
        ),
        // Progress bar shown while downloading.
        if (s.stage == SpeechModelStage.downloading ||
            s.stage == SpeechModelStage.extracting)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
            child: LinearProgressIndicator(
              value: s.stage == SpeechModelStage.extracting ? null : s.progress,
            ),
          ),
      ],
    );
  }

  Widget _subtitle(SpeechModelStatus s) {
    switch (s.stage) {
      case SpeechModelStage.notDownloaded:
        return Text(l10n.speechModelNotDownloaded(s.sizeMb));
      case SpeechModelStage.downloading:
        final int pct = (s.progress * 100).round();
        return Text(l10n.speechModelDownloading(pct));
      case SpeechModelStage.extracting:
        return Text(l10n.speechModelExtracting);
      case SpeechModelStage.downloaded:
        final String used = s.diskBytes > 0
            ? l10n.speechModelDiskUsage(
                '${(s.diskBytes / 1024 / 1024).toStringAsFixed(1)} MB',
              )
            : l10n.speechModelDownloaded;
        return Text(used);
      case SpeechModelStage.error:
        return Text(
          s.error ?? l10n.speechModelDownloadFailed,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
        );
      case SpeechModelStage.noModel:
        return Text(l10n.speechModelNoOffline);
    }
  }

  Widget? _actionButton(SpeechModelStatus s) {
    switch (s.stage) {
      case SpeechModelStage.notDownloaded:
      case SpeechModelStage.error:
        return IconButton(
          icon: const Icon(Icons.download_outlined),
          tooltip: l10n.speechModelDownload,
          onPressed: onDownload,
        );
      case SpeechModelStage.downloading:
      case SpeechModelStage.extracting:
        return IconButton(
          icon: const Icon(Icons.cancel_outlined),
          tooltip: l10n.speechModelCancel,
          onPressed: s.stage == SpeechModelStage.downloading ? onCancel : null,
        );
      case SpeechModelStage.downloaded:
        return IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: l10n.speechModelDelete,
          onPressed: onDelete,
        );
      case SpeechModelStage.noModel:
        return null;
    }
  }
}

/// Circular language-code avatar shown as the tile leading widget.
class _LangAvatar extends StatelessWidget {
  const _LangAvatar({required this.lang, required this.theme});

  final String lang;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    backgroundColor: theme.colorScheme.secondaryContainer,
    child: Text(
      lang.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: theme.colorScheme.onSecondaryContainer,
      ),
    ),
  );
}
