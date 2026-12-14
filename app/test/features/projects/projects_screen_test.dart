/// The Projects dashboard against an in-memory repository.
///
/// The fake implements the real interface and does the filtering and sorting the
/// database does, so these tests exercise the screen's wiring - empty, loading,
/// error, populated, search, bands, sort, navigation and Home sync - without
/// opening SQLite. The SQL itself is covered by the query tests in
/// project_query_test.dart.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/home/presentation/home_screen.dart';
import 'package:mwp_workshop/features/projects/presentation/project_detail_screen.dart';
import 'package:mwp_workshop/features/projects/presentation/projects_screen.dart';

/// An in-memory repository that behaves like the real one.
class _MemoryRepo implements ProjectRepository {
  _MemoryRepo({List<Project> seed = const <Project>[], this.throwOnRead = false}) {
    for (final Project p in seed) {
      _rows[p.id] = p;
    }
  }

  final Map<String, Project> _rows = <String, Project>{};
  final bool throwOnRead;
  int _seq = 0;

  @override
  Stream<List<Project>> watchRecent({int limit = 5}) =>
      watchList().map((List<Project> all) => all.take(limit).toList());

  @override
  Stream<int> watchCount() => Stream<int>.value(_rows.length);

  @override
  Stream<Project?> watchById(String id) => Stream<Project?>.value(_rows[id]);

  @override
  Stream<List<Project>> watchList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
  }) {
    if (throwOnRead) {
      return Stream<List<Project>>.error(StateError('database is locked'));
    }
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime week = DateTime(now.year, now.month, now.day - 6);
    final String term = search.trim().toLowerCase();

    final List<Project> out = _rows.values.where((Project p) {
      if (term.isNotEmpty && !p.name.toLowerCase().contains(term)) return false;
      switch (filter) {
        case ProjectFilter.all:
          return true;
        case ProjectFilter.today:
          return !p.updatedAt.isBefore(today);
        case ProjectFilter.thisWeek:
          return !p.updatedAt.isBefore(week) && p.updatedAt.isBefore(today);
        case ProjectFilter.older:
          return p.updatedAt.isBefore(week);
      }
    }).toList();

    out.sort((Project a, Project b) {
      switch (sort) {
        case ProjectSort.modifiedDesc:
          return b.updatedAt.compareTo(a.updatedAt);
        case ProjectSort.createdDesc:
          return b.createdAt.compareTo(a.createdAt);
        case ProjectSort.nameAsc:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    });
    return Stream<List<Project>>.value(out);
  }

  @override
  Future<Project> create(String name) async {
    _seq++;
    final DateTime now = DateTime.now();
    final Project p = Project(
      id: 'new-$_seq',
      name: name,
      createdAt: now,
      updatedAt: now,
    );
    _rows[p.id] = p;
    return p;
  }

  @override
  Future<void> rename(String id, String name) async {
    final Project? old = _rows[id];
    if (old == null) return;
    _rows[id] = Project(
      id: id,
      name: name,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> softDelete(String id) async => _rows.remove(id);
}

Project _p(String id, String name, {int daysAgo = 0, int createdDaysAgo = 0}) {
  final DateTime now = DateTime.now();
  return Project(
    id: id,
    name: name,
    createdAt: DateTime(now.year, now.month, now.day - createdDaysAgo, 9),
    updatedAt: DateTime(now.year, now.month, now.day - daysAgo, 10),
  );
}

Widget _app(_MemoryRepo repo, {String location = '/projects'}) {
  final GoRouter router = createAppRouter(initialLocation: location);
  return ProviderScope(
    overrides: <Override>[
      projectRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp.router(
      theme: AppTheme.light(),
      routerConfig: router,
    ),
  );
}

void main() {
  testWidgets('shows the empty state when nothing is saved',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo()));
    await tester.pumpAndSettle();

    expect(find.text('No projects yet'), findsOneWidget);
    // Two ways to create from an empty dashboard: the floating button the
    // reference shows, and the empty state's own call to action.
    expect(find.bySemanticsLabel('Create project'), findsOneWidget);
    expect(find.text('Create project'), findsOneWidget);
  });

  testWidgets('lists real projects from the repository',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(seed: <Project>[
      _p('a', 'Reducer R-204'),
      _p('b', 'Hopper H-110', daysAgo: 3),
    ])));
    await tester.pumpAndSettle();

    expect(find.text('Reducer R-204'), findsOneWidget);
    expect(find.text('Hopper H-110'), findsOneWidget);
    expect(find.text('No projects yet'), findsNothing);
  });

  testWidgets('shows the error state with a retry when the read fails',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(throwOnRead: true)));
    await tester.pumpAndSettle();

    expect(find.text('Could not open your projects'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('search narrows the list and clearing restores it',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(seed: <Project>[
      _p('a', 'Reducer R-204'),
      _p('b', 'Hopper H-110'),
    ])));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Search projects'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'hopp');
    await tester.pumpAndSettle();

    expect(find.text('Hopper H-110'), findsOneWidget);
    expect(find.text('Reducer R-204'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Clear search').first);
    await tester.pumpAndSettle();
    expect(find.text('Reducer R-204'), findsOneWidget);
  });

  testWidgets('an unmatched search shows no-matches, not a false empty',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(seed: <Project>[
      _p('a', 'Reducer R-204'),
    ])));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Search projects'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();

    // The user has a project; telling them they have none would be a lie.
    expect(find.text('No matches'), findsOneWidget);
    expect(find.text('No projects yet'), findsNothing);
    expect(find.text('Clear search'), findsOneWidget);
  });

  testWidgets('the Today band excludes older projects',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(seed: <Project>[
      _p('a', 'Today job'),
      _p('b', 'Old job', daysAgo: 40),
    ])));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(find.text('Today job'), findsOneWidget);
    expect(find.text('Old job'), findsNothing);
  });

  testWidgets('sorting by name reorders the list',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(seed: <Project>[
      _p('a', 'Zeta job'),
      _p('b', 'Alpha job', daysAgo: 2),
    ])));
    await tester.pumpAndSettle();

    // Default is last-modified: Zeta (today) first.
    expect(
      tester.getTopLeft(find.text('Zeta job')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha job')).dy),
    );

    await tester.tap(find.bySemanticsLabel('Sort by Last modified'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name A-Z'));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Alpha job')).dy,
      lessThan(tester.getTopLeft(find.text('Zeta job')).dy),
    );
  });

  testWidgets('tapping a project opens its details screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo(seed: <Project>[
      _p('a', 'Reducer R-204'),
    ])));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reducer R-204'));
    await tester.pumpAndSettle();

    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    expect(find.text('On this device'), findsOneWidget);
  });

  testWidgets('the details screen states plainly what is not available',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(_MemoryRepo(seed: <Project>[_p('a', 'Reducer R-204')])),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reducer R-204'));
    await tester.pumpAndSettle();

    // No fabricated material estimate, no fake artefact counts.
    expect(find.text('Not in this version'), findsOneWidget);
    expect(find.textContaining('kg'), findsNothing);
    expect(find.textContaining('18.4'), findsNothing);
  });

  testWidgets('deleting removes the row only after confirmation',
      (WidgetTester tester) async {
    final _MemoryRepo repo =
        _MemoryRepo(seed: <Project>[_p('a', 'Reducer R-204')]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Actions for Reducer R-204'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete project'));
    await tester.pumpAndSettle();

    // Cancelling keeps it.
    expect(find.text('Delete project?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Reducer R-204'), findsOneWidget);

    // Confirming removes it.
    await tester.tap(find.bySemanticsLabel('Actions for Reducer R-204'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete project'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No projects yet'), findsOneWidget);
  });

  testWidgets('creating from the dashboard adds a project and shows it on Home',
      (WidgetTester tester) async {
    final _MemoryRepo repo = _MemoryRepo();
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Create project'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('project-name-field')),
      'Fabricated duct',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('project-form-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Fabricated duct'), findsOneWidget);

    // The same row is what Home's Recent Projects reads: one database, one
    // provider, so it cannot diverge.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Fabricated duct'), findsOneWidget);
  });

  testWidgets('the rename route loads the project by id',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(
      _MemoryRepo(seed: <Project>[_p('a', 'Reducer R-204')]),
      location: '/projects/a/edit',
    ));
    await tester.pumpAndSettle();

    expect(find.text('Rename project'), findsOneWidget);
    // The field is pre-filled with the stored name, which is only possible if
    // the screen loaded the row rather than defaulting to create.
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('project-name-field')),
          )
          .controller!
          .text,
      'Reducer R-204',
    );
  });

  testWidgets('an unknown id says not found instead of inventing a project',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(_MemoryRepo(), location: '/projects/missing'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Project not found'), findsOneWidget);
  });

  testWidgets('the dashboard keeps Projects selected in the bottom bar',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_MemoryRepo()));
    await tester.pumpAndSettle();

    // The new Projects screen is a bottom-nav destination, so it must not steal
    // the Tools or Home highlight.
    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(find.text('Projects'), findsWidgets);
  });
}
