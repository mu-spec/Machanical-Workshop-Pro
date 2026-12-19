/// The shell that hosts the four bottom-navigation destinations.
///
/// The nav bar lives here, outside the routed child, so switching tabs does not
/// rebuild or re-animate the bar and the selected chip simply fades rather than
/// sliding in from nowhere.
///
/// Safe area is handled here: the body is inset for the status bar, and the bar
/// itself pads for the bottom gesture inset. Doing it in one place avoids the
/// double-inset bug that appears when both a `SafeArea` and a padded bar are
/// used together.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_system_ui.dart';
import '../../home/domain/home_section.dart';
import 'app_bottom_nav.dart';

class AppShell extends StatelessWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  HomeSection _sectionFor(String location) {
    // Phase 02: the shared Identify system belongs to Tools — the approved
    // finder references show the bottom bar with Tools active. `/find-part`
    // (the Home task card) opens the same system and maps here too, so the
    // bar never claims Home while a finder screen is showing.
    if (location.startsWith(AppRoutes.tools) ||
        location.startsWith(AppRoutes.identify) ||
        location == AppRoutes.findPart) {
      return HomeSection.tools;
    }
    if (location.startsWith(AppRoutes.projects)) return HomeSection.projects;
    if (location.startsWith(AppRoutes.library)) return HomeSection.library;
    return HomeSection.home;
  }

  void _onSelected(BuildContext context, HomeSection section) {
    switch (section) {
      case HomeSection.home:
        context.goNamed('home');
      case HomeSection.tools:
        context.goNamed('tools');
      case HomeSection.projects:
        context.goNamed('projects');
      case HomeSection.library:
        context.goNamed('library');
    }
  }

  @override
  Widget build(BuildContext context) {
    final String location = GoRouterState.of(context).uri.path;

    // The overlay style is asserted from inside the tree, not only from main().
    // `SystemChrome.setSystemUIOverlayStyle` sets a window attribute that the
    // platform re-applies from the Android theme whenever the Activity is
    // recreated; an AnnotatedRegion re-asserts it on every frame, so a black
    // navigation bar cannot come back after a theme change or process restore.
    // The Android theme is corrected too (NormalTheme); both halves are needed.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: appSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        // The bottom inset is consumed exactly once, by AppBottomNav, which
        // paints the surface behind the system bar itself. Insetting here as
        // well would leave a canvas-coloured gap between the bar and the
        // system bar.
        body: SafeArea(
          bottom: false,
          child: child,
        ),
        // Give the focused field and the routed page more room while the
        // keyboard is open; normal navigation is unchanged when it closes.
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : AppBottomNav(
                current: _sectionFor(location),
                onSelected: (HomeSection s) => _onSelected(context, s),
              ),
      ),
    );
  }
}
