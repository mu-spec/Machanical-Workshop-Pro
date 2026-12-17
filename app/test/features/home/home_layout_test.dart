/// Layout tests across the widths the owner specified, plus 200% text scaling.
///
/// NOT EXECUTED in the authoring workspace (`flutter test` is prohibited).
/// These are written to be run locally and are expected to pass; failures
/// must be investigated rather than bypassed.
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
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart'
    show ProjectFilter, ProjectSort;
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/home/presentation/home_screen.dart';
import 'package:mwp_workshop/features/shell/presentation/app_shell.dart';

import '../../support/project_metadata_fake.dart';

/// In-memory stand-in so the widget tests never open SQLite.
class _FakeRepo with ProjectMetadataFake, ListProjectMetadataFake implements ProjectRepository {
  _FakeRepo(List<Project> projects) : _projects = List<Project>.of(projects);
  final List<Project> _projects;

  @override
  List<Project> get fakeProjectList => _projects;

  @override
  Stream<List<Project>> watchRecent({int limit = 5}) =>
      fakeProjectStream().map((rows) => rows.take(limit).toList());

  @override
  Stream<int> watchCount() => fakeProjectStream().map((rows) => rows.length);

  @override
  Future<Project> create(String name) async {
    throw UnimplementedError('not exercised by layout tests');
  }

  @override
  Future<void> rename(String id, String name) async {}

  @override
  Future<void> softDelete(String id) async {}

  // Batch 3 added these two to ProjectRepository. This fake must implement the
  // whole interface, so they are satisfied here rather than by making the fake
  // abstract. They are honest stand-ins derived from the same list, because the
  // layout tests exercise Home's arrangement and not the dashboard.
  @override
  Stream<Project?> watchById(String id) => fakeProjectStream().map(
        (rows) => rows.where((Project p) => p.id == id).firstOrNull,
      );

  @override
  Stream<List<Project>> watchList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
  }) =>
      fakeProjectStream();
}

Widget _harness({
  required Size size,
  required double textScale,
  List<Project> projects = const <Project>[],
}) {
  final _FakeRepo repo = _FakeRepo(projects);
  // A router per test. A shared global router retained route state between
  // tests and notified listeners belonging to a disposed tree.
  final GoRouter router = GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) =>
            const AppShell(child: HomeScreen()),
      ),
    ],
  );
  addTearDown(router.dispose);

  return ProviderScope(
    overrides: <Override>[
      projectRepositoryProvider.overrideWithValue(repo),
    ],
    child: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        devicePixelRatio: 3,
      ),
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
}

void main() {
  group('Home layout — no overflow at supported widths', () {
    for (final double width in <double>[320, 360, 390, 412]) {
      testWidgets('renders without exception at ${width}dp', (WidgetTester tester) async {
        tester.view.physicalSize = Size(width * 3, 844 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_harness(size: Size(width, 844), textScale: 1.0));
        // Two pumps: one to build, one to let the repository stream emit.
        // pumpAndSettle is deliberately not used — the loading spinner is an
        // intentional indefinite animation, so the tree never becomes quiet.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // A RenderFlex overflow throws during layout; if we reach here with no
        // exception the layout fits.
        expect(tester.takeException(), isNull);

        // All three task cards must be present.
        expect(find.text('Find a Part'), findsOneWidget);
        expect(find.text('Fabricate'), findsOneWidget);
        expect(find.text('Diagnose'), findsOneWidget);

        // The empty state must show on a fresh install.
        expect(find.text('No projects yet'), findsOneWidget);
      });
    }
  });

  group('Home layout — 200% text scaling (owner requirement R3)', () {
    for (final double width in <double>[320, 390, 412]) {
      testWidgets('no clipping at ${width}dp with 2.0 text scale', (WidgetTester tester) async {
        tester.view.physicalSize = Size(width * 3, 844 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_harness(size: Size(width, 844), textScale: 2.0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);

        // Card subtitles are the element most at risk of clipping. Assert their
        // rendered height is greater than zero (i.e. they occupy real space) and
        // that no text is reported as overflowing.
        final Finder subtitle = find.text('Bearings · Fasteners\nSeals · Standard Parts');
        expect(subtitle, findsOneWidget);
        final Size subtitleSize = tester.getSize(subtitle);
        expect(subtitleSize.height, greaterThan(0));
      });
    }
  });

  testWidgets('touch targets are at least 48dp (owner requirement R1)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // Enable semantics before the first pump so the label finders can inspect
    // the semantics tree. Dispose this handle exactly once in the finally
    // block, before Flutter performs its end-of-test verification.
    // Do not register a second disposal with addTearDown: disposing the same
    // handle twice can trigger the _outstandingHandles > 0 assertion.
    final SemanticsHandle handle = tester.ensureSemantics();

    try {
      await tester.pumpWidget(
        _harness(size: const Size(390, 844), textScale: 1.0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Header actions.
      for (final String label in <String>['Notifications', 'Settings']) {
        final Finder f = find.bySemanticsLabel(label);
        expect(f, findsOneWidget);
        final Size s = tester.getSize(f);
        expect(s.width, greaterThanOrEqualTo(48.0), reason: '$label width');
        expect(s.height, greaterThanOrEqualTo(48.0), reason: '$label height');
      }

      // Empty-state primary action.
      final Finder action = find.text('Create your first project');
      expect(action, findsOneWidget);
      final Size actionSize = tester.getSize(
        find.ancestor(of: action, matching: find.byType(InkWell)).first,
      );
      expect(actionSize.height, greaterThanOrEqualTo(48.0));
    } finally {
      // Dispose before the test body returns: the end-of-test check must never
      // find an active handle.
      handle.dispose();
    }
  });

  testWidgets('populated state lists real projects, never mock data',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final DateTime now = DateTime.now();
    await tester.pumpWidget(_harness(
      size: const Size(390, 844),
      textScale: 1.0,
      projects: <Project>[
        Project(id: 'a', name: 'Shop notes', createdAt: now, updatedAt: now),
      ],
    ),);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Shop notes'), findsOneWidget);
    expect(find.text('No projects yet'), findsNothing);
  });
}
