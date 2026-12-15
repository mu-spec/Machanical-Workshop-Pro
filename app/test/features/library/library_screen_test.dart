/// The Library foundation: four approved categories, each honest about what is
/// not there yet, and no fabricated records or counts anywhere.
library;

// ignore: deprecated_member_use
import 'package:drift/native.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/library/presentation/library_screen.dart';

Future<GoRouter> _boot(
  WidgetTester tester, {
  String initialLocation = '/library',
}) async {
  final GoRouter router = GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(
        path: '/library',
        builder: (BuildContext context, GoRouterState state) =>
            const LibraryScreen(),
        routes: <RouteBase>[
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
  );
  addTearDown(router.dispose);

  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  group('categories', () {
    testWidgets('shows the four approved categories, in order', (tester) async {
      await _boot(tester);
      final List<String> titles = <String>[
        'Mechanical parts',
        'Materials',
        '3D models',
        'Saved references',
      ];
      double lastY = -1;
      for (final String t in titles) {
        expect(find.text(t), findsOneWidget, reason: t);
        final double y = tester.getTopLeft(find.text(t)).dy;
        expect(y, greaterThan(lastY), reason: '$t should be below the previous');
        lastY = y;
      }
    });

    testWidgets('each category states its honest availability', (tester) async {
      await _boot(tester);
      expect(
        find.text('The identify system opens with the loaded catalogue.'),
        findsOneWidget,
      );
      expect(find.text('Material data arrives in Phase 03.'), findsOneWidget);
      expect(find.text('Validated models arrive in Phase 08.'), findsOneWidget);
      expect(
        find.text('Your saved part references live here.'),
        findsOneWidget,
      );
    });

    testWidgets('nothing on the Library claims to hold real data', (tester) async {
      await _boot(tester);
      // No invented counts, no bearing designations, no material grades.
      expect(find.textContaining('6204'), findsNothing);
      expect(find.textContaining('S275'), findsNothing);
      expect(find.textContaining('items'), findsNothing);
      expect(
        find.textContaining(
          'The Library holds reference material once validated catalogue',
        ),
        findsOneWidget,
      );
    });

    testWidgets('each category reuses existing artwork', (tester) async {
      await _boot(tester);
      final Iterable<Image> images =
          tester.widgetList<Image>(find.byType(Image));
      expect(images.length, 4);
      for (final Image image in images) {
        expect(image.image, isA<AssetImage>());
      }
    });
  });

  group('category destinations', () {
    testWidgets('a not-yet-available category still opens its honest state',
        (tester) async {
      await _boot(tester);
      await tester.tap(find.text('Materials'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCategoryScreen), findsOneWidget);
      expect(find.text('Not available yet'), findsOneWidget);
      expect(find.textContaining('Phase 03'), findsOneWidget);
    });

    testWidgets('Mechanical parts opens the real identify destination',
        (tester) async {
      await _boot(tester);
      await tester.tap(find.text('Mechanical parts'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCategoryScreen), findsOneWidget);
      expect(find.text('Not available yet'), findsNothing);
      // Genuine counts from the loaded bundle, never invented.
      expect(find.textContaining('records compiled'), findsWidgets);
      expect(find.textContaining('25'), findsWidgets);
      expect(
        find.text('Open Mechanical Parts Finder'),
        findsOneWidget,
      );
    });

    testWidgets('an unknown category id shows a plain not-found state',
        (tester) async {
      await _boot(tester, initialLocation: '/library/not-a-category');
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.text('Not available yet'), findsNothing);
    });

    testWidgets('Back returns to the Library', (tester) async {
      await _boot(tester);
      await tester.tap(find.text('Materials'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCategoryScreen), findsNothing);
      expect(find.text('Mechanical parts'), findsOneWidget);
    });
  });

  group('accessibility and layout', () {
    testWidgets('each row is one labelled control with its availability',
        (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _boot(tester);
      expect(
        find.bySemanticsLabel(
          'Mechanical parts. Bearings, fasteners, seals and more. '
          'The identify system opens with the loaded catalogue.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('survives 320dp at 200% text without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _boot(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('artwork presentation', () {
    testWidgets(
        'category thumbnails are contained with an optical inset, not '
        'cover-cropped', (tester) async {
      await _boot(tester);
      final List<Image> images =
          tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(4));
      for (final Image image in images) {
        expect(
          image.fit,
          BoxFit.contain,
          reason: 'the approved renders fill their square frames, so `cover` '
              'jammed the subject against the rounded tile clip',
        );
      }

      // The tile footprint is unchanged — only the artwork's fit and optical
      // size inside it move — so the card layout cannot drift.
      final Finder firstImage = find.byType(Image).first;
      final List<SizedBox> tiles = tester
          .widgetList<SizedBox>(
            find.ancestor(of: firstImage, matching: find.byType(SizedBox)),
          )
          .toList();
      expect(
        tiles.any((SizedBox box) => box.width == 52 && box.height == 52),
        isTrue,
        reason: 'the 52x52 tile footprint must stay exactly as approved',
      );
      final List<Padding> insets = tester
          .widgetList<Padding>(
            find.ancestor(of: firstImage, matching: find.byType(Padding)),
          )
          .toList();
      expect(
        insets.any(
          (Padding padding) =>
              padding.padding == const EdgeInsets.all(AppSpacing.sm),
        ),
        isTrue,
        reason: 'a 6dp optical inset holds the subject off the rounded clip '
            'at the Settings tile\'s 40dp optical size',
      );
    });

    testWidgets('the category banner shows the whole approved render',
        (tester) async {
      await _boot(tester, initialLocation: '/library/parts');
      final Image image = tester.widget<Image>(find.byType(Image));
      expect(
        image.fit,
        BoxFit.contain,
        reason: '`cover` scaled the square source to the full banner width '
            'and showed only a middle slice — enlarged and cropped',
      );
      expect(image.height, 160, reason: 'the banner box itself is unchanged');
      expect(image.alignment, Alignment.center);
      expect(tester.takeException(), isNull);
    });
  });
}
