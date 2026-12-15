/// Root widget.
///
/// Three things worth noting:
///  * `textScaler` is clamped to 2.0. The owner requires 200% to work; beyond
///    that the OS setting can go to 3.2x on some devices and no fixed-composition
///    design survives it gracefully. Clamping at 2.0 is a documented, deliberate
///    decision rather than an accident.
///  * the router is created once and disposed with the app.
///  * the routed tree is not built until the stored onboarding preference has
///    been read — see the builder below. That is what stops a fresh install
///    from flashing Home before Welcome.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/providers/app_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_system_ui.dart';
import 'core/theme/app_theme.dart';
import 'features/startup/presentation/startup_screen.dart';

class MwpApp extends ConsumerStatefulWidget {
  const MwpApp({super.key});

  @override
  ConsumerState<MwpApp> createState() => _MwpAppState();
}

class _MwpAppState extends ConsumerState<MwpApp> {
  /// Created once. Building it inside `build` would reset navigation state on
  /// every rebuild.
  ///
  /// The container is handed over so the router's first-launch gate can read the
  /// stored preference. Read in `initState` via `ref.read` deliberately: the
  /// router must not be rebuilt when the preference changes, only consulted.
  late final GoRouter _router = createAppRouter(
    container: ProviderScope.containerOf(context, listen: false),
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Watched in `build`, not inside the builder callback: the preference is
    // the gate. Until it has a value, neither Home nor Welcome may be drawn —
    // the router's redirect (and its refresh listenable) makes the destination
    // decision, and this gate decides *when* anything is painted at all. A
    // returning user's first painted frame is Home; a fresh install's is
    // Welcome. Watching also rebuilds the builder when the answer arrives,
    // which is the moment the gate opens.
    final settings = ref.watch(appSettingsProvider);

    return MaterialApp.router(
      title: 'Mechanical Workshop Pro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // Light only in Batch 1, declared explicitly so the OS cannot swap in a
      // dark theme the design has not specified.
      themeMode: ThemeMode.light,
      routerConfig: _router,
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData mq = MediaQuery.of(context);

        // The gated body. `hasValue` (not `isLoading`) so a stream that
        // re-subscribes with a previous value keeps the app on screen instead
        // of re-gating; an error with no value at all is shown honestly with
        // a retry rather than guessed at.
        final Widget body;
        if (settings.hasValue) {
          body = child ?? const SizedBox.shrink();
        } else if (settings.hasError) {
          body = StartupScreen.failed(
            onRetry: () => ref.invalidate(appSettingsProvider),
          );
        } else {
          body = const StartupScreen();
        }

        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 1.0,
              maxScaleFactor: 2.0,
            ),
          ),
          // Asserted for every route, not only inside the shell: the system
          // bar style is a window attribute the platform can re-apply from the
          // Android theme (Activity recreation, process restore), and screens
          // outside the shell — Welcome, Settings, this startup state — have
          // no other per-frame assertion. Same value the shell uses, so the
          // approved navigation bar cannot drift on any screen.
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: appSystemUiOverlayStyle,
            child: body,
          ),
        );
      },
    );
  }
}
