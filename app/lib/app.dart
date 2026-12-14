/// Root widget.
///
/// Two things worth noting:
///  * `textScaler` is clamped to 2.0. The owner requires 200% to work; beyond
///    that the OS setting can go to 3.2x on some devices and no fixed-composition
///    design survives it gracefully. Clamping at 2.0 is a documented, deliberate
///    decision rather than an accident.
///  * the router is created once and disposed with the app.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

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
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 1.0,
              maxScaleFactor: 2.0,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
