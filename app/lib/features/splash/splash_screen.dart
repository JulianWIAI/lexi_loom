/// Splash screen for Lexi Loom.
///
/// Shown at app start before any other screen. Responsibilities:
///   1. Display the app logo while [PackManager] initialises.
///   2. Navigate to /browse on success.
///   3. Show a clear error state on failure, distinguishing between
///      a schema-version mismatch ([PackSchemaException]) and a generic error.
///   4. Provide a Retry button that re-triggers [PackManagerNotifier.reload].
///
/// Architecture position: features/splash layer — initial route in core/router.dart.
library;

import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../data/pack_manager.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/notification_service_provider.dart';

/// Splash / initialisation screen.
///
/// Uses [ConsumerStatefulWidget] so it can call [context.goNamed] once after
/// the first successful pack-load without triggering a rebuild loop.
class SplashScreen extends ConsumerStatefulWidget {
  /// Creates the splash screen.
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  /// Tracks whether navigation away from splash has already been triggered
  /// so we don't call goNamed twice if the provider rebuilds.
  bool _navigated = false;

  /// Tracks whether the reminder reschedule has already run this session.
  bool _reminderRescheduled = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final AsyncValue<PackManager> packState = ref.watch(packManagerProvider);
    // Watch the live progress step emitted by PackManager.open so the splash
    // shows a human-readable status line during asset copies.
    final String step = ref.watch(packLoadProgressProvider);

    // Navigate to Browse as soon as packs are ready, but only once.
    packState.whenData((_) {
      if (!_navigated && mounted) {
        _navigated = true;
        // Schedule after the current frame so we don't call goNamed inside build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.goNamed(kRouteExplore);
        });
      }

      // Back-fill English headwords for pre-v3 vocab entries.  The provider
      // is idempotent; subsequent calls are no-ops once all rows are resolved.
      ref.read(vocabReResolveProvider);

      // Reschedule the daily reminder once per session so changes to the
      // device's local timezone (e.g. travel) are picked up on restart.
      if (!_reminderRescheduled) {
        _reminderRescheduled = true;
        _rescheduleReminderIfEnabled();
      }
    });

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: packState.when(
            loading: () => _LoadingView(l10n: l10n, step: step),
            data: (_) => _LoadingView(l10n: l10n, step: step),
            error: (Object err, _) => _ErrorView(
              l10n: l10n,
              error: err,
              onRetry: () {
                _navigated = false;
                ref.read(packManagerProvider.notifier).reload();
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Reads the reminder settings and re-applies the daily notification schedule.
  ///
  /// Called once after packs load so that timezone changes (e.g. travel) are
  /// picked up on the next app start without requiring the user to re-open Settings.
  Future<void> _rescheduleReminderIfEnabled() async {
    final bool enabled = await ref
        .read(reminderEnabledProvider.future)
        .catchError((_) => false);
    if (!enabled) return;
    final int hour = await ref
        .read(reminderHourProvider.future)
        .catchError((_) => kPracticeReminderHourDefault);
    final int minute = await ref
        .read(reminderMinuteProvider.future)
        .catchError((_) => kPracticeReminderMinuteDefault);
    try {
      await ref
          .read(notificationServiceProvider)
          .scheduleDailyReminder(hour: hour, minute: minute);
    } catch (error) {
      // Scheduling is best-effort at startup. Keep the app usable and surface
      // the diagnostic in logs; Settings remains the place to repair it.
      debugPrint('Could not restore daily reminder: $error');
    }
  }
}

// ── Private view widgets ──────────────────────────────────────────────────────

/// View shown while the packs are loading.
class _LoadingView extends StatelessWidget {
  const _LoadingView({required this.l10n, required this.step});

  final AppLocalizations l10n;

  /// Current loading step emitted by [PackManager.open], or empty string.
  ///
  /// When non-empty, displayed instead of the generic [AppLocalizations.splashLoading]
  /// string so the user sees which file is being copied or opened.
  final String step;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      // Placeholder logo — the user replaces the image at kLogoPath.
      Image.asset(
        kLogoPath,
        width: 120,
        height: 120,
        // If the placeholder asset is somehow absent, show a fallback icon.
        // Dart 3.7+ allows repeated _ wildcards for ignored parameters.
        errorBuilder: (_, _, _) => const Icon(Icons.translate, size: 120),
      ),
      const SizedBox(height: 32),
      const CircularProgressIndicator(),
      const SizedBox(height: 16),
      // Show the specific step when available, otherwise the generic message.
      Text(step.isNotEmpty ? step : l10n.splashLoading),
    ],
  );
}

/// View shown when pack initialisation fails.
class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.l10n,
    required this.error,
    required this.onRetry,
  });

  final AppLocalizations l10n;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // Choose title and body based on the specific error type.
    final String title;
    final String body;

    if (error is DebugMixedPacksException) {
      final DebugMixedPacksException e = error as DebugMixedPacksException;
      title = l10n.splashErrorDebugMixedPacksTitle;
      body = l10n.splashErrorDebugMixedPacksBody(e.message);
    } else if (error is PackSchemaException) {
      final PackSchemaException e = error as PackSchemaException;
      title = l10n.splashErrorSchemaTitle;
      // gen-l10n generates positional parameters for ARB placeholders.
      body = l10n.splashErrorSchemaBody(
        e.foundVersion.toString(),
        kSchemaVersionMin.toString(),
        kSchemaVersionMax.toString(),
      );
    } else {
      title = l10n.splashErrorTitle;
      body = l10n.splashErrorBody;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: onRetry, child: Text(l10n.splashRetry)),
        ],
      ),
    );
  }
}
