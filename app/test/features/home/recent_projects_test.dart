/// Tests for the three real states of Recent Projects.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/recent_projects_section.dart';

Widget _wrap(List<Override> overrides) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: RecentProjectsSection(
            onCreateProject: () {},
            onOpenProject: (Project p) {},
            onViewAll: () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the empty state when there are no projects',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(<Override>[
      recentProjectsProvider.overrideWith(
        (Ref ref) => Stream<List<Project>>.value(const <Project>[]),
      ),
    ]),);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('No projects yet'), findsOneWidget);
    expect(find.text('Create your first project'), findsOneWidget);
  });

  testWidgets('shows an error state with retry when the stream fails',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(<Override>[
      recentProjectsProvider.overrideWith(
        (Ref ref) => Stream<List<Project>>.error(Exception('db down')),
      ),
    ]),);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The error path must be visible, not silently an empty list — showing
    // "no projects" when the database failed would be a lie.
    expect(find.text('Could not open your projects'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('lists projects when rows exist', (WidgetTester tester) async {
    final DateTime now = DateTime.now();
    await tester.pumpWidget(_wrap(<Override>[
      recentProjectsProvider.overrideWith(
        (Ref ref) => Stream<List<Project>>.value(<Project>[
          Project(id: '1', name: 'Workshop A', createdAt: now, updatedAt: now),
          Project(id: '2', name: 'Workshop B', createdAt: now, updatedAt: now),
        ]),
      ),
    ]),);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Workshop A'), findsOneWidget);
    expect(find.text('Workshop B'), findsOneWidget);
    expect(find.text('No projects yet'), findsNothing);
  });
}
