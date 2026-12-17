/// Global search, driven through the real router.
///
/// These use the app's actual `createAppRouter` and a fake in-memory project
/// repository, so the navigation assertions are about the real route table: a
/// result row taps through to a destination that genuinely exists. The file
/// gateway and database are never opened here.
library;

import '../../support/project_metadata_fake.dart';

import '../../support/workshop_profile_fake.dart';

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart' show ProjectFilter, ProjectSort;
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/home_search_bar.dart';
import 'package:mwp_workshop/features/library/presentation/library_screen.dart';
import 'package:mwp_workshop/features/projects/presentation/project_detail_screen.dart';
import 'package:mwp_workshop/features/search/presentation/global_search_screen.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';
import 'package:mwp_workshop/features/settings/presentation/data_storage_screen.dart';
import 'package:mwp_workshop/features/settings/presentation/settings_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/calculators/calculator_library_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/tool_module_screen.dart';

class _MemoryProjectRepo with ProjectMetadataFake, ListProjectMetadataFake implements ProjectRepository {
  _MemoryProjectRepo(List<Project> projects) : _projects = List<Project>.of(projects);

  final List<Project> _projects;

  @override
  List<Project> get fakeProjectList => _projects;

  @override
  Stream<List<Project>> watchList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
  }) =>
      fakeProjectStream();

  @override
  Stream<List<Project>> watchRecent({int limit = 5}) =>
      fakeProjectStream().map((rows) => rows.take(limit).toList());

  @override
  Stream<int> watchCount() => fakeProjectStream().map((rows) => rows.length);

  @override
  Stream<Project?> watchById(String id) =>
      fakeProjectStream().map((rows) =>
          rows.where((Project p) => p.id == id).firstOrNull);

  @override
  Future<Project> create(String name) => throw UnimplementedError();
  @override
  Future<void> rename(String id, String name) => throw UnimplementedError();
  @override
  Future<void> softDelete(String id) => throw UnimplementedError();
}

class _FakeSettingsRepo with WorkshopProfileFake implements SettingsRepository {
  @override
  Stream<AppSettingsSnapshot> watch() => Stream<AppSettingsSnapshot>.value(
        const AppSettingsSnapshot(
          unitSystem: UnitSystem.metric,
          onboardingCompleted: true,
        ),
      );
  @override
  Future<void> setUnitSystem(UnitSystem system) async {}
  @override
  Future<void> completeOnboarding() async {}
  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {}
}

Future<GoRouter> _boot(
  WidgetTester tester, {
  List<Project> projects = const <Project>[],
  String initialLocation = AppRoutes.search,
}) async {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      projectRepositoryProvider.overrideWithValue(_MemoryProjectRepo(projects)),
      settingsRepositoryProvider.overrideWithValue(_FakeSettingsRepo()),
    ],
  );
  addTearDown(container.dispose);

  final GoRouter router = createAppRouter(
    container: container,
    initialLocation: initialLocation,
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  for (int i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  return router;
}

Project _p(String id, String name) => Project(
      id: id,
      name: name,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );

void main() {
  group('states', () {
    testWidgets('an empty query shows the empty-query state', (tester) async {
      await _boot(tester, projects: <Project>[_p('1', 'Reducer plate')]);
      expect(find.text('Search your workshop'), findsOneWidget);
      expect(find.text('No matching results'), findsNothing);
    });

    testWidgets('a query with no match shows the genuine no-results state',
        (tester) async {
      await _boot(tester, projects: <Project>[_p('1', 'Reducer plate')]);
      await tester.enterText(find.byType(TextField), 'xyzzy-nothing');
      await tester.pump();
      expect(find.text('No matching results'), findsOneWidget);
      expect(find.text('Search your workshop'), findsNothing);
    });

    testWidgets('the Parts segment is honest, not empty and not fabricated',
        (tester) async {
      await _boot(tester, projects: <Project>[_p('1', 'Reducer plate')]);
      await tester.tap(find.text('Parts'));
      await tester.pump();

      expect(find.text('Parts search is not available yet'), findsOneWidget);
      expect(find.textContaining('Phase 02'), findsOneWidget);
      // It must not pretend to have results, and must not fall through to the
      // generic "no matching results" wording, which would be misleading.
      expect(find.text('No matching results'), findsNothing);
      expect(find.text('Reducer plate'), findsNothing);
    });
  });

  group('results and grouping', () {
    testWidgets('a matching project is listed under Projects', (tester) async {
      await _boot(tester, projects: <Project>[
        _p('1', 'Reducer plate'),
        _p('2', 'Bracket jig'),
      ],);
      await tester.enterText(find.byType(TextField), 'reducer');
      await tester.pump();

      expect(find.text('Reducer plate'), findsOneWidget);
      expect(find.text('Bracket jig'), findsNothing);
      expect(find.text('PROJECTS'), findsOneWidget);
    });

    testWidgets('tools and destinations appear under their own headings',
        (tester) async {
      await _boot(tester);
      await tester.enterText(find.byType(TextField), 'calculator');
      await tester.pump();

      expect(find.text('Calculators'), findsOneWidget);
      expect(find.text('TOOLS'), findsOneWidget);
    });

    testWidgets('the Tools filter does not show destinations', (tester) async {
      await _boot(tester);
      await tester.tap(find.text('Tools'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'settings');
      await tester.pump();

      // "Settings" is a destination, not a tool: the Tools segment must not
      // list it.
      expect(find.text('Settings'), findsNothing);
      expect(find.text('No matching results'), findsOneWidget);
    });

    testWidgets('the Projects filter excludes tools', (tester) async {
      await _boot(tester, projects: <Project>[_p('1', 'Reducer plate')]);
      await tester.tap(find.text('Projects'));
      await tester.pump();
      expect(find.text('Calculators'), findsNothing);
      expect(find.text('Reducer plate'), findsOneWidget);
    });
  });

  group('query entry and clearing', () {
    testWidgets('the initial query from Home pre-fills the field', (tester) async {
      await _boot(
        tester,
        projects: <Project>[_p('1', 'Reducer plate')],
        initialLocation: '${AppRoutes.search}?q=reducer',
      );
      // The field is pre-filled and the results are already filtered.
      expect(find.text('Reducer plate'), findsOneWidget);
      final TextField field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'reducer');
    });

    testWidgets('clearing empties the field and returns to the empty state',
        (tester) async {
      await _boot(
        tester,
        projects: <Project>[_p('1', 'Reducer plate')],
        initialLocation: '${AppRoutes.search}?q=reducer',
      );
      expect(find.text('Reducer plate'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Clear search'));
      await tester.pump();

      expect(find.text('Reducer plate'), findsNothing);
      expect(find.text('Search your workshop'), findsOneWidget);
    });

    testWidgets('the clear control only appears when there is text',
        (tester) async {
      await _boot(tester);
      expect(find.bySemanticsLabel('Clear search'), findsNothing);
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pump();
      expect(find.bySemanticsLabel('Clear search'), findsOneWidget);
    });
  });

  group('navigation', () {
    testWidgets('a project result opens its detail route', (tester) async {
      await _boot(
        tester,
        projects: <Project>[_p('id-42', 'Reducer plate')],
        initialLocation: '${AppRoutes.search}?q=reducer',
      );
      await tester.tap(find.text('Reducer plate'));
      await tester.pumpAndSettle();
      expect(find.byType(ProjectDetailScreen), findsOneWidget);
    });

    testWidgets('a tool result opens the tool route', (tester) async {
      await _boot(
        tester,
        initialLocation: '${AppRoutes.search}?q=calculator',
      );
      // Phase 03: the Calculators module opens its real library — the
      // placeholder shell is no longer behind this result. The registry
      // entries precede the module row, so scroll it into view first.
      await tester.ensureVisible(find.text('Calculators'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calculators'));
      await tester.pumpAndSettle();
      expect(find.byType(CalculatorLibraryScreen), findsOneWidget);
    });

    testWidgets('a destination result opens the destination', (tester) async {
      await _boot(
        tester,
        initialLocation: '${AppRoutes.search}?q=backup',
      );
      await tester.tap(find.text('Data & Storage'));
      await tester.pumpAndSettle();
      expect(find.byType(DataStorageScreen), findsOneWidget);
    });

    testWidgets('a Library destination reaches the Library screen',
        (tester) async {
      await _boot(
        tester,
        initialLocation: '${AppRoutes.search}?q=library',
      );
      await tester.tap(find.text('Library').first);
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('Settings destination reaches the Settings screen',
        (tester) async {
      await _boot(
        tester,
        initialLocation: '${AppRoutes.search}?q=settings',
      );
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('Back returns to search with the query still applied',
        (tester) async {
      await _boot(
        tester,
        projects: <Project>[_p('id-42', 'Reducer plate')],
        initialLocation: '${AppRoutes.search}?q=reducer',
      );
      await tester.tap(find.text('Reducer plate'));
      await tester.pumpAndSettle();
      // The detail screen's back control returns to the search with the query.
      final NavigatorState nav = tester.state(find.byType(Navigator).last);
      nav.pop();
      await tester.pumpAndSettle();
      expect(find.byType(GlobalSearchScreen), findsOneWidget);
      expect(find.text('Reducer plate'), findsOneWidget);
    });

    testWidgets('the search screen Back control returns to Home',
        (tester) async {
      // Opened from Home, as in real use: Back must land on Home, not a blank
      // stack. A cold start directly on /search has nothing to pop, which is
      // the router's behaviour and not something search invents.
      await _boot(tester, initialLocation: AppRoutes.home);
      // Submitting a query on Home's pill opens search pre-filled — the wiring
      // Batch 5 replaced the old explainer dialog with.
      await tester.enterText(find.byType(HomeSearchBar), 'reducer');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.byType(GlobalSearchScreen), findsOneWidget);
      final TextField field = tester.widget<TextField>(
        find.descendant(
          of: find.byType(GlobalSearchScreen),
          matching: find.byType(TextField),
        ),
      );
      expect(field.controller!.text, 'reducer');
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(GlobalSearchScreen), findsNothing);
    });
  });

  group('accessibility and layout', () {
    testWidgets('segments expose selected state', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _boot(tester);
      // The All segment begins selected.
      expect(
        tester.getSemantics(find.bySemanticsLabel('All')),
        matchesSemantics(label: 'All', isButton: true, hasSelectedState: true, isSelected: true),
      );

      await tester.tap(find.text('Tools'));
      await tester.pump();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Tools')),
        matchesSemantics(label: 'Tools', isButton: true, hasSelectedState: true, isSelected: true),
      );
      handle.dispose();
    });

    testWidgets('survives 320dp at 200% text without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _boot(tester, projects: <Project>[_p('1', 'A very long project name indeed')]);
      await tester.enterText(find.byType(TextField), 'reducer');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
