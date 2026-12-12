/// GoRouter configuration.
///
/// A single shell holds the four bottom-navigation destinations so the nav bar
/// and its selected-chip animation survive tab switches, which a naive
/// push-per-screen router would break.
///
/// Batch 1 registers Home for real. Projects, Tools and Library are registered
/// because the bottom navigation is part of this batch's scope and must be
/// honest; each is a labelled placeholder, not a feature. Settings and the
/// three task-card destinations are pushed on top of the shell.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/home_screen.dart';
import '../../features/placeholder/presentation/not_available_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import 'app_routes.dart';

/// Builds a router with its own state.
///
/// Deliberately a function, not a global. A global `GoRouter` is shared by every
/// widget test in the process, so a route change in one test notifies listeners
/// belonging to an already-disposed test tree — which surfaced as
/// `pumpAndSettle` timeouts followed by cascading renderer assertion failures.
///
/// The running app calls this once, in `MwpApp`. Tests construct their own.
/// Route definitions are unchanged.
GoRouter createAppRouter({String initialLocation = AppRoutes.home}) =>
    GoRouter(
  initialLocation: initialLocation,
  // Batch 1 has no deep links from outside the app, so nothing else can
  // navigate here. Named routes are used explicitly rather than magic strings.
  routes: <RouteBase>[
    ShellRoute(
      builder: (BuildContext context, GoRouterState state, Widget child) =>
          AppShell(child: child),
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.home,
          name: 'home',
          builder: (BuildContext context, GoRouterState state) =>
              const HomeScreen(),
        ),
        GoRoute(
          path: AppRoutes.tools,
          name: 'tools',
          builder: (BuildContext context, GoRouterState state) =>
              const NotAvailableScreen(
            title: 'Tools',
            body: 'Bearing Finder, the calculators, Fabrication Studio and '
                'Machine Doctor are built in their own batches. Nothing here '
                'is stubbed with a fake result.',
            icon: Icons.build_outlined,
          ),
        ),
        GoRoute(
          path: AppRoutes.projects,
          name: 'projects',
          builder: (BuildContext context, GoRouterState state) =>
              const NotAvailableScreen(
            title: 'Projects',
            body: 'The full project browser, part lists and cut plans arrive '
                'in a later batch. Projects you create from Home are already '
                'saved locally and are listed there.',
            icon: Icons.folder_outlined,
          ),
        ),
        GoRoute(
          path: AppRoutes.library,
          name: 'library',
          builder: (BuildContext context, GoRouterState state) =>
              const NotAvailableScreen(
            title: 'Library',
            body: 'Reference material, standards and saved calculations arrive '
                'in a later batch.',
            icon: Icons.menu_book_outlined,
          ),
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.settings,
      name: 'settings',
      builder: (BuildContext context, GoRouterState state) =>
          const NotAvailableScreen(
        title: 'Settings',
        body: 'Settings, units and theme arrive in a later batch.',
        icon: Icons.settings_outlined,
      ),
    ),
    GoRoute(
      path: AppRoutes.notifications,
      name: 'notifications',
      builder: (BuildContext context, GoRouterState state) =>
          const NotAvailableScreen(
        title: 'Notifications',
        body: 'There is no notification system in this batch, which is why the '
            'bell in the header carries no unread count.',
        icon: Icons.notifications_none_rounded,
      ),
    ),
    // The three task cards are real navigation. Each lands on an honest
    // statement of what does not exist yet — no fake calculator, no invented
    // parts catalogue, no simulated diagnosis.
    GoRoute(
      path: AppRoutes.findPart,
      name: 'findPart',
      builder: (BuildContext context, GoRouterState state) =>
          const NotAvailableScreen(
        title: 'Find a Part',
        body: 'Bearings, fasteners, seals and standard parts need a licensed '
            'catalogue, which is not in place yet. Rather than show invented '
            'part numbers, this screen does nothing until that catalogue '
            'exists.',
        icon: Icons.search_rounded,
      ),
    ),
    GoRoute(
      path: AppRoutes.fabricate,
      name: 'fabricate',
      builder: (BuildContext context, GoRouterState state) =>
          const NotAvailableScreen(
        title: 'Fabricate',
        body: 'Patterns, developments, reducers and transitions need verified '
            'formula sources before they can produce a number. That review is '
            'outstanding, so no calculation is offered here yet.',
        icon: Icons.architecture_rounded,
      ),
    ),
    GoRoute(
      path: AppRoutes.diagnose,
      name: 'diagnose',
      builder: (BuildContext context, GoRouterState state) =>
          const NotAvailableScreen(
        title: 'Diagnose',
        body: 'System checks, fault finding and maintenance guidance need a '
            'technical reviewer to sign off the reference content. Until then '
            'this screen offers no diagnosis.',
        icon: Icons.troubleshoot_rounded,
      ),
    ),
  ],
);
