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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/home_screen.dart';
import '../../features/identify/presentation/bearing_finder_screen.dart';
import '../../features/identify/presentation/belt_screen.dart';
import '../../features/identify/presentation/compare_screen.dart';
import '../../features/identify/presentation/fastener_screen.dart';
import '../../features/identify/presentation/fitting_screen.dart';
import '../../features/identify/presentation/identify_screen.dart';
import '../../features/identify/presentation/matches_screen.dart';
import '../../features/identify/presentation/part_detail_screen.dart';
import '../../features/identify/presentation/scan_screen.dart';
import '../../features/identify/presentation/seal_screen.dart';
import '../../features/identify/presentation/thread_reference_screen.dart';
import '../../features/machine_doctor/presentation/cause_assessment_screen.dart';
import '../../features/machine_doctor/presentation/error_codes_screen.dart';
import '../../features/machine_doctor/presentation/fault_tree_screen.dart';
import '../../features/machine_doctor/presentation/inspection_screen.dart';
import '../../features/machine_doctor/presentation/machine_detail_screen.dart';
import '../../features/machine_doctor/presentation/machine_doctor_hub_screen.dart';
import '../../features/machine_doctor/presentation/machine_form_screen.dart';
import '../../features/machine_doctor/presentation/machine_list_screen.dart';
import '../../features/machine_doctor/presentation/machine_scan_screen.dart';
import '../../features/annotation/presentation/annotation_screen.dart';
import '../../features/cutting/presentation/polygon_nesting/polygon_nesting_screen.dart';
import '../../features/library3d/presentation/model_details_screen.dart';
import '../../features/library3d/presentation/model_library_screen.dart';
import '../../features/library3d/presentation/viewer_screen.dart';
import '../../features/machine_doctor/presentation/nameplate_screen.dart';
import '../../features/machine_doctor/presentation/reminders_screen.dart';
import '../../features/machine_doctor/presentation/service_history_screen.dart';
import '../../features/machine_doctor/presentation/service_log_screen.dart';
import '../../features/onboarding/presentation/onboarding_flow_screen.dart';
import '../../features/projects/presentation/project_detail_screen.dart';
import '../../features/projects/presentation/project_form_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../../features/projects/presentation/projects_screen.dart';
import '../../features/search/presentation/global_search_screen.dart';
import '../../features/placeholder/presentation/not_available_screen.dart';
import '../../features/settings/presentation/data_storage_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/units_screen.dart';
import '../../features/customers/presentation/customers_screen.dart';
import '../../features/customers/presentation/customer_edit_screen.dart';
import '../../features/customers/presentation/customer_detail_screen.dart';
import '../../features/projects/presentation/project_edit_screen.dart';
import '../../features/workshop/presentation/workshop_profile_screen.dart';
import '../../features/workshop/presentation/quotations_screen.dart';
import '../../features/workshop/presentation/quotation_preview_screen.dart';
import '../../features/workshop/presentation/quote_builder_screen.dart';
import '../../features/workshop/presentation/quote_line_editor_screen.dart';
import '../../features/workshop/presentation/invoice_editor_screen.dart';
import '../../features/workshop/presentation/inventory_screen.dart';
import '../../features/workshop/presentation/stock_item_screen.dart';
import '../../features/workshop/presentation/stock_edit_screen.dart';
import '../../features/workshop/presentation/stock_move_screen.dart';
import '../../features/workshop/presentation/reports_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/tools/domain/tool_module.dart';
import '../../features/tools/presentation/calculators/calculator_detail_screen.dart';
import '../../features/tools/presentation/calculators/calculator_library_screen.dart';
import '../../features/tools/presentation/calculators/calculation_history_screen.dart';
import '../../features/tools/presentation/formula/formula_library_screen.dart';
import '../../features/tools/presentation/materials/material_compare_screen.dart';
import '../../features/tools/presentation/materials/material_detail_screen.dart';
import '../../features/tools/presentation/materials/materials_library_screen.dart';
import '../../features/tools/presentation/tool_module_screen.dart';
import '../../features/tools/presentation/tools_screen.dart';
import '../../features/cutting/presentation/compare_plans_screen.dart';
import '../../features/cutting/presentation/cut_home_screen.dart';
import '../../features/cutting/presentation/cut_results_router.dart';
import '../../features/cutting/presentation/cut_setup_screen.dart';
import '../../features/cutting/presentation/cut_stock_screen.dart';
import '../../features/fabrication/presentation/bom_screen.dart';
import '../../features/fabrication/presentation/export_screen.dart';
import '../../features/fabrication/presentation/fabrication_editor_screen.dart';
import '../../features/fabrication/presentation/family_drawing_screen.dart';
import '../../features/fabrication/presentation/family_grid_screen.dart';
import '../../features/fabrication/presentation/pattern_details_screen.dart';
import '../../features/fabrication/presentation/pattern_preview_screen.dart';
import '../../features/fabrication/presentation/preview3d_screen.dart';
import '../providers/app_providers.dart';
import '../../features/settings/domain/unit_system.dart';
import '../../features/studio/presentation/assembly_export_screen.dart';
import '../../features/studio/presentation/motion_readout_screen.dart';
import '../../features/studio/presentation/studio_hub_screen.dart';
import '../../features/studio/presentation/studio_screen.dart';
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
/// Notifies the router when the condition the first-launch gate depends on
/// changes.
///
/// **This exists because its absence was a real defect.** `redirect` is called
/// when the router processes a location, so a redirect that depends on
/// asynchronously-loaded state will not re-run when that state arrives unless
/// something tells the router to re-evaluate. Without this, a fresh install whose
/// settings read completes *after* the first route was processed stayed on Home
/// instead of being sent to onboarding — the gate consulted `null`, returned
/// "no opinion", and was never asked again. Proven by a test that fails without
/// this listener.
///
/// It fires only when the two gate inputs actually change. Reloading on every
/// settings emission would re-run the router on unrelated changes (a unit-system
/// switch) and flicker the navigation stack for no reason.
class _OnboardingGateListenable extends ChangeNotifier {
  _OnboardingGateListenable(this._container) {
    _completed = _container.read(onboardingCompletedProvider);
    _container.listen<AsyncValue<AppSettingsSnapshot>>(
      appSettingsProvider,
      (
        AsyncValue<AppSettingsSnapshot>? previous,
        AsyncValue<AppSettingsSnapshot> next,
      ) {
        final bool? completed = next.valueOrNull?.onboardingCompleted;
        if (completed == _completed) return;
        _completed = completed;
        notifyListeners();
      },
      fireImmediately: false,
    );
  }

  final ProviderContainer _container;
  bool? _completed;

  /// The answer the router should act on.
  ///
  /// The redirect reads this rather than re-reading `onboardingCompletedProvider`
  /// from the container. That re-read looked equivalent and was not: this
  /// listener is called from inside Riverpod's own notification for
  /// `appSettingsProvider`, and a dependent provider's recomputation is deferred
  /// while that notification is in flight, so the redirect saw the stale `null`
  /// and returned "no opinion" for a second time. Keeping the value here makes
  /// the ordering irrelevant.
  bool? get completed => _completed;
}

GoRouter createAppRouter({
  String initialLocation = AppRoutes.home,
  ProviderContainer? container,
}) {
  final _OnboardingGateListenable? gate =
      container == null ? null : _OnboardingGateListenable(container);

  return _buildRouter(
    initialLocation: initialLocation,
    container: container,
    gate: gate,
  );
}

GoRouter _buildRouter({
  required String initialLocation,
  required ProviderContainer? container,
  required _OnboardingGateListenable? gate,
}) =>
    GoRouter(
  initialLocation: initialLocation,

  // ── Batch 4 correction: the gate is re-evaluated when the answer arrives ───
  //
  // `redirect` below reads the stored preference, which is streamed from SQLite.
  // The router asks `redirect` when it processes a location, so unless something
  // refreshes it the gate is consulted exactly once, before the first read has
  // completed, and never again. See [_OnboardingGateListenable].
  refreshListenable: gate,
  // ── Batch 4: the first-launch gate ────────────────────────────────────────
  //
  // Onboarding is shown when, and only when, the stored preference says it has
  // not been completed. Three deliberate properties:
  //
  //  * **It waits rather than guesses.** While the settings stream has not
  //    emitted, `onboardingCompletedProvider` is null and the redirect returns
  //    null — no navigation. Guessing `false` would flash the welcome screen at
  //    a returning user on every cold start; guessing `true` would skip
  //    onboarding entirely on a fresh install.
  //  * **It only redirects away from Home.** A deep link, a restored stack or a
  //    test starting at `/projects` is left alone, so the gate cannot hijack
  //    ordinary navigation.
  //  * **It never sends a user *to* onboarding once completed.** After completion
  //    the condition is false and this redirect does nothing at all, so there is
  //    no route from Home back into the flow.
  redirect: (BuildContext context, GoRouterState state) {
    if (container == null) return null;
    // Read through the gate when there is one: see [_OnboardingGateListenable.completed].
    final bool? completed =
        gate?.completed ?? container.read(onboardingCompletedProvider);
    if (completed == null) return null;

    final String location = state.matchedLocation;
    final bool inOnboarding =
        location == AppRoutes.onboarding || location.startsWith('${AppRoutes.onboarding}/');

    // Phase 04: the Home task card opens the real Fabrication Studio
    // (m40) — the honest placeholder it used to show is gone.
    if (location == AppRoutes.fabricate) {
      return AppRoutes.toolFabrication;
    }

    if (!completed) {
      // A cold-start deep link (a notification, a saved shortcut, an OS-restored
      // route) must not skip the welcome flow. Before this, the gate only
      // redirected away from `AppRoutes.home`, so a link straight to `/projects`
      // on a fresh install reached real screens with onboarding unresolved.
      //
      // The flow itself is the one place that is always allowed, or the redirect
      // would loop on its own destination.
      return inOnboarding ? null : AppRoutes.onboarding;
    }

    // Completed: the flow is not reachable, but nothing else is affected. This is
    // what keeps the gate from hijacking ordinary navigation.
    return inOnboarding ? AppRoutes.home : null;
  },
  // Batch 1 has no deep links from outside the app, so nothing else can
  // navigate here. Named routes are used explicitly rather than magic strings.
  routes: <RouteBase>[
    // Outside the shell on purpose: onboarding is not a tab, has no bottom
    // navigation, and must not be reachable from Home once completed.
    GoRoute(
      path: AppRoutes.onboarding,
      name: 'onboarding',
      builder: (BuildContext context, GoRouterState state) {
        final UnitSystem? stored = container?.read(appSettingsProvider).valueOrNull
            ?.unitSystem;
        return OnboardingFlowScreen(
          initialUnitSystem: stored,
          onFinished: () => context.go(AppRoutes.home),
        );
      },
    ),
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
            //
            // Phase 02/03 exceptions open their real systems instead of the
            // shared placeholder shell: Part Identifier → Identify (task §6),
            // Calculators → the grouped library, Materials → the record
            // library. Everything else keeps [ToolModuleScreen].
            for (final ToolModule module in ToolModule.all)
              GoRoute(
                path: _modulePath(module.id),
                name: 'tool-${module.id}',
                builder: (BuildContext context, GoRouterState state) =>
                    switch (module.id) {
                      'part-identifier' => const IdentifyScreen(),
                      'calculators' => const CalculatorLibraryScreen(),
                      'materials' => const MaterialsLibraryScreen(),
                      'fabrication' => const FamilyGridScreen(),
                      'cutting-optimizer' => const CutHomeScreen(),
                      'viewer3d' => const ModelLibraryScreen(),
                      _ => ToolModuleScreen(module: module),
                    },
              ),

            // ── Phase 08 ──────────────────────────────────────────────
            GoRoute(
              path: '3d-viewer/viewer',
              name: 'viewer3dModel',
              builder: (BuildContext context, GoRouterState state) =>
                  ModelViewerScreen(
                entryId: state.uri.queryParameters['model'],
                importedId: state.uri.queryParameters['imported'],
              ),
            ),
            GoRoute(
              path: '3d-viewer/details',
              name: 'modelDetails',
              builder: (BuildContext context, GoRouterState state) =>
                  ModelDetailsById(
                      entryId: state.uri.queryParameters['model'] ?? ''),
            ),
            GoRoute(
              path: 'drawing-measurement',
              name: 'drawingMeasurement',
              builder: (BuildContext context, GoRouterState state) =>
                  const AnnotationScreen(),
            ),
            GoRoute(
              path: 'cutting-optimizer/polygon-nesting',
              name: 'polygonNesting',
              builder: (BuildContext context, GoRouterState state) =>
                  const PolygonNestingScreen(),
            ),

            // ── Phase 04: Fabrication Studio ─────────────────────────────
            //
            // m40 (the module route above) → m41 editor at `f/:familyId`,
            // then the pushed sub-screens. Absolute builders live in
            // [AppRoutes] so a saved link matches this tree exactly.

            GoRoute(
              path: 'fabrication-studio/f/:familyId',
              name: 'fabrication-family',
              builder: (BuildContext context, GoRouterState state) =>
                  FabricationEditorScreen(
                familyId: state.pathParameters['familyId'] ?? '',
              ),
              routes: <RouteBase>[
                GoRoute(
                  path: 'preview',
                  name: 'fabrication-preview',
                  builder: (BuildContext context, GoRouterState state) =>
                      PatternPreviewScreen(
                    familyId: state.pathParameters['familyId'] ?? '',
                  ),
                ),
                GoRoute(
                  path: 'preview3d',
                  name: 'fabrication-preview3d',
                  builder: (BuildContext context, GoRouterState state) =>
                      Preview3dScreen(
                    familyId: state.pathParameters['familyId'] ?? '',
                  ),
                ),
                GoRoute(
                  path: 'details',
                  name: 'fabrication-details',
                  builder: (BuildContext context, GoRouterState state) =>
                      PatternDetailsScreen(
                    familyId: state.pathParameters['familyId'] ?? '',
                  ),
                ),
                GoRoute(
                  path: 'bom',
                  name: 'fabrication-bom',
                  builder: (BuildContext context, GoRouterState state) =>
                      BomScreen(
                    familyId: state.pathParameters['familyId'] ?? '',
                  ),
                ),
                GoRoute(
                  path: 'export',
                  name: 'fabrication-export',
                  builder: (BuildContext context, GoRouterState state) =>
                      ExportScreen(
                    familyId: state.pathParameters['familyId'] ?? '',
                  ),
                ),
                GoRoute(
                  path: 'drawing',
                  name: 'fabrication-drawing',
                  builder: (BuildContext context, GoRouterState state) =>
                      FamilyDrawingScreen(
                    familyId: state.pathParameters['familyId'] ?? '',
                  ),
                ),
              ],
            ),

            // ── Phase 05: Cutting Optimizer ───────────────────────────
            //
            // m48 setup → m49/m50 results (one `run` route renders the
            // layout for the session's mode) → m52 compare, m51 stock.
            // Saved plans reopen from the home screen with their
            // original stored result.

            GoRoute(
              path: 'cutting-optimizer/setup',
              name: 'tool-cutting-setup',
              builder: (BuildContext context, GoRouterState state) =>
                  const CutSetupScreen(),
            ),
            GoRoute(
              path: 'cutting-optimizer/run',
              name: 'tool-cutting-run',
              builder: (BuildContext context, GoRouterState state) =>
                  const CutResultsRouterScreen(),
            ),
            GoRoute(
              path: 'cutting-optimizer/compare',
              name: 'tool-cutting-compare',
              builder: (BuildContext context, GoRouterState state) =>
                  const ComparePlansScreen(),
            ),
            GoRoute(
              path: 'cutting-optimizer/stock',
              name: 'tool-cutting-stock',
              builder: (BuildContext context, GoRouterState state) =>
                  const CutStockScreen(),
            ),

            // ── Phase 03: the calculator template and its siblings ─────
            //
            // Registered after the module loop; the deeper paths are listed
            // most-specific first so `history` is never swallowed by `:id`,
            // and `materials-library/compare` precedes `materials-library/:id`
            // so a static path is never captured as a material id.
            GoRoute(
              path: 'calculators/:id/history',
              name: 'tool-calculator-history',
              builder: (BuildContext context, GoRouterState state) =>
                  CalculationHistoryScreen(
                calculatorId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: 'calculators/:id',
              name: 'tool-calculator',
              builder: (BuildContext context, GoRouterState state) =>
                  CalculatorDetailScreen(
                calculatorId: state.pathParameters['id']!,
                // Reopen support: history rows push `?run=<id>` so the
                // template restores the original inputs, units and version.
                runId: state.uri.queryParameters['run'],
              ),
            ),
            GoRoute(
              path: 'formulas',
              name: 'tool-formulas',
              builder: (BuildContext context, GoRouterState state) =>
                  const FormulaLibraryScreen(),
            ),
            GoRoute(
              path: 'materials-library/compare',
              name: 'tool-material-compare',
              builder: (BuildContext context, GoRouterState state) =>
                  MaterialCompareScreen(
                initialFocus: state.uri.queryParameters['focus'],
              ),
            ),
            GoRoute(
              path: 'materials-library/:id',
              name: 'tool-material',
              builder: (BuildContext context, GoRouterState state) =>
                  MaterialDetailScreen(
                materialId: state.pathParameters['id']!,
              ),
            ),
          ],
        ),
        // ── Phase 02: the shared Mechanical Parts Finder system ─────────────
        //
        // Inside the shell so the bottom bar stays visible with Tools
        // highlighted (the approved finder references show exactly that).
        GoRoute(
          path: AppRoutes.identify,
          name: 'identify',
          builder: (BuildContext context, GoRouterState state) =>
              const IdentifyScreen(),
          routes: <RouteBase>[
            GoRoute(
              path: 'bearings',
              name: 'identifyBearings',
              builder: (BuildContext context, GoRouterState state) =>
                  const BearingFinderScreen(),
            ),
            GoRoute(
              path: 'fasteners',
              name: 'identifyFasteners',
              builder: (BuildContext context, GoRouterState state) =>
                  const FastenerScreen(),
              routes: <RouteBase>[
                GoRoute(
                  path: 'reference',
                  name: 'identifyFastenerReference',
                  builder: (BuildContext context, GoRouterState state) =>
                      const ThreadReferenceScreen(),
                ),
              ],
            ),
            GoRoute(
              path: 'seals',
              name: 'identifySeals',
              builder: (BuildContext context, GoRouterState state) =>
                  const SealScreen(),
            ),
            GoRoute(
              path: 'belts',
              name: 'identifyBelts',
              builder: (BuildContext context, GoRouterState state) =>
                  const BeltScreen(),
            ),
            GoRoute(
              path: 'fittings',
              name: 'identifyFittings',
              builder: (BuildContext context, GoRouterState state) =>
                  const FittingScreen(),
            ),
            GoRoute(
              path: 'scan',
              name: 'identifyScan',
              builder: (BuildContext context, GoRouterState state) =>
                  const ScanScreen(),
            ),
            GoRoute(
              path: 'results',
              name: 'identifyResults',
              builder: (BuildContext context, GoRouterState state) =>
                  const MatchesScreen(),
            ),
            GoRoute(
              path: 'compare',
              name: 'identifyCompare',
              builder: (BuildContext context, GoRouterState state) =>
                  const CompareScreen(),
            ),
            GoRoute(
              path: 'part/:id',
              name: 'identifyPart',
              builder: (BuildContext context, GoRouterState state) =>
                  PartDetailScreen(
                partId: state.pathParameters['id'] ?? '',
              ),
            ),
          ],
        ),
        // The Phase 01 task-card path stays valid: a bookmark to
        // `/find-part` now opens the real Identify system (alias, not a
        // second implementation).
        GoRoute(
          path: AppRoutes.findPart,
          name: 'findPart',
          builder: (BuildContext context, GoRouterState state) =>
              const IdentifyScreen(),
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
                      ProjectEditScreen(
                    // The id, not a hydrated object: this route is
                    // addressable by URL, so the screen loads the row
                    // itself and can say honestly that a deleted project
                    // no longer exists. (Phase 06 m59: the full metadata
                    // form replaces the Phase 02 rename-only form.)
                    projectId: state.pathParameters['id'] ?? '',
                  ),
                ),
              ],
            ),
          ],
        ),
        // Batch 5 replaces the placeholder with the real Library foundation:
        // four approved categories, each honest about being empty until its
        // catalogue phase ships. The category route is nested, so the shell keeps
        // Library highlighted on every screen in the section.
        GoRoute(
          path: AppRoutes.library,
          name: 'library',
          builder: (BuildContext context, GoRouterState state) =>
              const LibraryScreen(),
          routes: <RouteBase>[
            // Phase 09 — Design Studio: the advanced workspace sits as a
            // Library category (Navigation_Flows) with its own routes
            // declared BEFORE the generic ':id' matcher.
            GoRoute(
              path: 'studio',
              name: 'designStudio',
              builder: (BuildContext context, GoRouterState state) =>
                  const DesignStudioHubScreen(),
              routes: <RouteBase>[
                GoRoute(
                  path: 'edit',
                  name: 'designStudioEdit',
                  builder: (BuildContext context, GoRouterState state) =>
                      StudioScreen(
                    assemblyId:
                        state.uri.queryParameters['assembly'],
                  ),
                ),
                GoRoute(
                  path: 'motion',
                  name: 'motionReadout',
                  builder: (BuildContext context, GoRouterState state) =>
                      const MotionReadoutScreen(),
                ),
                GoRoute(
                  path: 'export',
                  name: 'assemblyExport',
                  builder: (BuildContext context, GoRouterState state) =>
                      const AssemblyExportScreen(),
                ),
              ],
            ),
            GoRoute(
              path: ':id',
              name: 'libraryCategory',
              builder: (BuildContext context, GoRouterState state) =>
                  LibraryCategoryScreen(
                categoryId: state.pathParameters['id'] ?? '',
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.settings,
      name: 'settings',
      builder: (BuildContext context, GoRouterState state) =>
          const SettingsScreen(),
      routes: <RouteBase>[
        // Units is real and working. The other three are the established honest
        // placeholder: they are kept because the approved reference shows them,
        // and they state plainly that nothing is behind them yet. No row in
        // Settings pretends to work.
        GoRoute(
          path: 'units',
          name: 'settingsUnits',
          builder: (BuildContext context, GoRouterState state) =>
              const UnitsScreen(mode: UnitsScreenMode.settings),
        ),
        GoRoute(
          path: 'data',
          name: 'settingsData',
          builder: (BuildContext context, GoRouterState state) =>
              const DataStorageScreen(),
        ),
        GoRoute(
          path: 'export',
          name: 'settingsExport',
          builder: (BuildContext context, GoRouterState state) =>
              const NotAvailableScreen(
            title: 'Export & Reports',
            body: 'There is nothing to export yet. PDF reports, drawings and cut '
                'plans need the engineering modules that produce them, and none '
                'of those exist in this batch.',
            icon: Icons.picture_as_pdf_outlined,
          ),
        ),
        GoRoute(
          path: 'workshop',
          name: 'settingsWorkshop',
          builder: (BuildContext context, GoRouterState state) =>
              const WorkshopProfileScreen(),
        ),
        GoRoute(
          path: 'reports',
          name: 'settingsReports',
          builder: (BuildContext context, GoRouterState state) =>
              const ReportsScreen(),
        ),
        GoRoute(
          path: 'about',
          name: 'settingsAbout',
          builder: (BuildContext context, GoRouterState state) =>
              const NotAvailableScreen(
            title: 'About',
            body: 'Version information and third-party licences are not shown '
                'yet. This screen deliberately does not invent a version number '
                'or a licence list.',
            icon: Icons.info_outline_rounded,
          ),
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.search,
      name: 'search',
      builder: (BuildContext context, GoRouterState state) =>
          GlobalSearchScreen(
        initialQuery: state.uri.queryParameters['q'] ?? '',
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
    // ── Phase 06: management destinations (pushed, no new nav) ──────────────
    GoRoute(
      path: AppRoutes.customers,
      name: 'customers',
      builder: (BuildContext context, GoRouterState state) =>
          const CustomersScreen(),
      routes: <RouteBase>[
        GoRoute(
          path: 'new',
          name: 'customerNew',
          builder: (BuildContext context, GoRouterState state) =>
              const CustomerEditScreen(),
        ),
        GoRoute(
          path: ':id',
          name: 'customerDetail',
          builder: (BuildContext context, GoRouterState state) =>
              CustomerDetailScreen(
            customerId: state.pathParameters['id'] ?? '',
          ),
          routes: <RouteBase>[
            GoRoute(
              path: 'edit',
              name: 'customerEdit',
              builder: (BuildContext context, GoRouterState state) =>
                  CustomerEditScreen(
                customerId: state.pathParameters['id'],
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.quotes,
      name: 'quotes',
      builder: (BuildContext context, GoRouterState state) =>
          const QuotationsScreen(),
      routes: <RouteBase>[
        GoRoute(
          path: ':id',
          name: 'quotePreview',
          builder: (BuildContext context, GoRouterState state) =>
              QuotationPreviewScreen(
            quotationId: state.pathParameters['id'] ?? '',
          ),
          routes: <RouteBase>[
            GoRoute(
              path: 'edit',
              name: 'quoteBuilder',
              builder: (BuildContext context, GoRouterState state) =>
                  QuoteBuilderScreen(
                quotationId: state.pathParameters['id'] ?? '',
              ),
            ),
            GoRoute(
              path: 'line',
              name: 'quoteLineEditor',
              builder: (BuildContext context, GoRouterState state) =>
                  QuoteLineEditorScreen(
                quotationId: state.pathParameters['id'] ?? '',
                lineIndex:
                    int.tryParse(state.uri.queryParameters['index'] ?? ''),
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.invoiceEditPath,
      name: 'invoiceEditor',
      builder: (BuildContext context, GoRouterState state) =>
          InvoiceEditorScreen(
        invoiceId: state.pathParameters['id'] ?? '',
      ),
    ),
    GoRoute(
      path: AppRoutes.inventory,
      name: 'inventory',
      builder: (BuildContext context, GoRouterState state) =>
          const InventoryScreen(),
      routes: <RouteBase>[
        GoRoute(
          path: 'new',
          name: 'stockNew',
          builder: (BuildContext context, GoRouterState state) =>
              const StockEditScreen(),
        ),
        GoRoute(
          path: ':id',
          name: 'stockItem',
          builder: (BuildContext context, GoRouterState state) =>
              StockItemScreen(
            stockItemId: state.pathParameters['id'] ?? '',
          ),
          routes: <RouteBase>[
            GoRoute(
              path: 'edit',
              name: 'stockEdit',
              builder: (BuildContext context, GoRouterState state) =>
                  StockEditScreen(
                stockItemId: state.pathParameters['id'],
              ),
            ),
            GoRoute(
              path: 'move',
              name: 'stockMove',
              builder: (BuildContext context, GoRouterState state) =>
                  StockMoveScreen(
                stockItemId: state.pathParameters['id'] ?? '',
              ),
            ),
          ],
        ),
      ],
    ),
    // Phase 07: the task card and the reserved module address both build
    // the real Machine Doctor hub. Find a Part moved into the shell
    // above (Phase 02 Identify system); Fabricate stays the Phase 04
    // placeholder until its own phase lands.
    GoRoute(
      path: AppRoutes.diagnose,
      name: 'diagnose',
      builder: (BuildContext context, GoRouterState state) =>
          const MachineDoctorHubScreen(),
    ),
    GoRoute(
      path: AppRoutes.machineDoctor,
      name: 'machineDoctor',
      builder: (BuildContext context, GoRouterState state) =>
          const MachineDoctorHubScreen(),
    ),
    GoRoute(
      path: AppRoutes.machineList,
      name: 'machineList',
      builder: (BuildContext context, GoRouterState state) =>
          const MachineListScreen(),
    ),
    GoRoute(
      path: AppRoutes.machineNew,
      name: 'machineNew',
      builder: (BuildContext context, GoRouterState state) =>
          const MachineFormScreen(),
    ),
    GoRoute(
      path: AppRoutes.machineDetailPath,
      name: 'machineDetail',
      builder: (BuildContext context, GoRouterState state) =>
          MachineDetailScreen(machineId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: AppRoutes.machineEditPath,
      name: 'machineEdit',
      builder: (BuildContext context, GoRouterState state) =>
          MachineFormScreen(editId: state.pathParameters['id']),
    ),
    GoRoute(
      path: AppRoutes.faultTree,
      name: 'faultTree',
      builder: (BuildContext context, GoRouterState state) =>
          FaultTreeScreen(machineId: state.uri.queryParameters['machine']),
    ),
    GoRoute(
      path: AppRoutes.causesPath,
      name: 'causes',
      builder: (BuildContext context, GoRouterState state) =>
          CauseAssessmentScreen(
        investigationId: state.pathParameters['id']!,
      ),
    ),
    GoRoute(
      path: AppRoutes.machineScan,
      name: 'machineScan',
      builder: (BuildContext context, GoRouterState state) =>
          const MachineScanScreen(),
    ),
    GoRoute(
      path: AppRoutes.serviceLog,
      name: 'serviceLog',
      builder: (BuildContext context, GoRouterState state) =>
          ServiceLogScreen(machineId: state.uri.queryParameters['machine']),
    ),
    GoRoute(
      path: AppRoutes.inspection,
      name: 'inspection',
      builder: (BuildContext context, GoRouterState state) => InspectionScreen(
        machineId: state.uri.queryParameters['machine'],
        inspectionId: state.uri.queryParameters['inspection'],
      ),
    ),
    GoRoute(
      path: AppRoutes.reminders,
      name: 'reminders',
      builder: (BuildContext context, GoRouterState state) =>
          RemindersScreen(machineId: state.uri.queryParameters['machine']),
    ),
    GoRoute(
      path: AppRoutes.errorCodes,
      name: 'errorCodes',
      builder: (BuildContext context, GoRouterState state) =>
          const ErrorCodesScreen(),
    ),
    GoRoute(
      path: AppRoutes.serviceHistory,
      name: 'serviceHistory',
      builder: (BuildContext context, GoRouterState state) =>
          ServiceHistoryScreen(
        machineId: state.uri.queryParameters['machine']!,
      ),
    ),
    GoRoute(
      path: AppRoutes.nameplate,
      name: 'nameplate',
      builder: (BuildContext context, GoRouterState state) =>
          NameplateScreen(machineId: state.uri.queryParameters['machine']),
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
