/// GoRouter configuration.
///
/// A single shell holds the four bottom-navigation destinations so the nav bar
/// and its selected-chip animation survive tab switches, which a naive
/// push-per-screen router would break.
///
/// Batch 1 registers Home for real. Batch 2 replaces the Tools placeholder with
/// the real dashboard and registers six module routes beneath it. Projects and
/// Library remain labelled placeholders. Settings, Notifications and the three
/// task-card destinations are pushed on top of the shell.
///
/// The six Tools module routes live *inside* the [ShellRoute] on purpose: the
/// shell maps `/tools*` to [HomeSection.tools], so opening a module keeps Tools
/// highlighted rather than dropping the bar back to Home. They are reached with
/// `pushNamed`, so the system back gesture returns to the dashboard.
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
import '../../features/projects/presentation/project_detail_screen.dart';
import '../../features/projects/presentation/project_form_screen.dart';
import '../../features/projects/presentation/projects_screen.dart';
import '../../features/placeholder/presentation/not_available_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/tools/domain/tool_module.dart';
import '../../features/tools/presentation/tool_module_screen.dart';
import '../../features/tools/presentation/tools_screen.dart';
import 'app_routes.dart';

/// Builds a router with its own state.
///
/// Deliberately a function, not a global. A global `GoRouter` is shared by every
/// widget test in the process, so a route change in one test notifies listeners
/// belonging to an already-disposed test tree — which surfaced as
/// `pumpAndSettle` timeouts followed by cascading renderer assertion failures.
///
/// The running app calls this once, in `MwpApp`. Tests construct their own.
/// Batch 2 adds the Tools dashboard and its six module routes; nothing else
/// about the route table changed.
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
              const ToolsScreen(),
          routes: <RouteBase>[
            // Six dedicated module routes, one shared component. Each name is
            // `tool-<id>` and each screen is built from the matching
            // [ToolModule] record, so the title, artwork, capabilities and
            // availability text can never disagree with the tile that opened it.
            for (final ToolModule module in ToolModule.all)
              GoRoute(
                path: _modulePath(module.id),
                name: 'tool-${module.id}',
                builder: (BuildContext context, GoRouterState state) =>
                    ToolModuleScreen(module: module),
              ),
          ],
        ),
        // Batch 3 replaces the placeholder with the real dashboard, and adds the
        // create, detail and rename routes beneath it. All four live inside the
        // ShellRoute because the shell maps `/projects*` to
        // HomeSection.projects, so the bottom bar keeps Projects highlighted on
        // every screen in this section, as the reference shows.
        GoRoute(
          path: AppRoutes.projects,
          name: 'projects',
          builder: (BuildContext context, GoRouterState state) =>
              const ProjectsScreen(),
          routes: <RouteBase>[
            GoRoute(
              path: 'new',
              name: 'projectCreate',
              builder: (BuildContext context, GoRouterState state) =>
                  const ProjectFormScreen(),
            ),
            GoRoute(
              path: ':id',
              name: 'projectDetail',
              builder: (BuildContext context, GoRouterState state) =>
                  ProjectDetailScreen(
                projectId: state.pathParameters['id'] ?? '',
              ),
              routes: <RouteBase>[
                GoRoute(
                  path: 'edit',
                  name: 'projectEdit',
                  builder: (BuildContext context, GoRouterState state) =>
                      ProjectFormScreen(
                    // The id, not a hydrated object: this route is addressable
                    // by URL, so the screen loads the row itself and can say
                    // honestly that a deleted project no longer exists.
                    existingId: state.pathParameters['id'],
                  ),
                ),
              ],
            ),
          ],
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

/// The sub-path for a module id, relative to [AppRoutes.tools].
///
/// Written as an explicit map rather than string-built from the id, so a module
/// id can never silently invent a new public URL — three of these reuse the
/// paths Batch 1 reserved, and a fourth module picking up a reserved path by
/// accident would be a routing change nobody reviewed.
String _modulePath(String id) {
  switch (id) {
    case 'calculators':
      return 'calculators';
    case 'part-identifier':
      return 'part-identifier';
    case 'fabrication':
      return 'fabrication-studio';
    case 'cutting-optimizer':
      return 'cutting-optimizer';
    case 'materials':
      return 'materials-library';
    case 'viewer3d':
      return '3d-viewer';
  }
  // Unreachable: every id in [ToolModule.all] is handled above, and a new module
  // without a path is a programming error, not a user-facing state.
  throw ArgumentError.value(id, 'id', 'no route path registered for tool module');
}
