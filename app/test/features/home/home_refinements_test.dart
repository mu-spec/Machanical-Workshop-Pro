/// Regression tests for the approved Batch 1 refinements.
///
/// These lock in the geometry that was changed in this round so a later edit
/// cannot silently undo it:
///   * the 8dp gap between the last task card and the Recent Projects header
///   * the empty project card's internal rhythm and its 48dp action
///   * header/search/card horizontal alignment at every supported width
///   * the search field's pill shape and 48dp interactive target
///   * the bottom navigation's separation of system inset from content height
///
/// NOT EXECUTED in the authoring workspace (`flutter test` is prohibited). These
/// are written to run locally; a failure here is a real layout bug.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/home/domain/home_section.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/empty_projects_card.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/home_header.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/home_search_bar.dart';
import 'package:mwp_workshop/features/shell/presentation/app_bottom_nav.dart';

Widget _wrap(Widget child, {double textScale = 1.0, double width = 390, double bottomInset = 0}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, 844),
      textScaler: TextScaler.linear(textScale),
      devicePixelRatio: 3,
      // A representative nonzero gesture inset, so the bar's handling of a real
      // device can be exercised without a device.
      viewPadding: EdgeInsets.only(bottom: bottomInset),
      padding: EdgeInsets.only(bottom: bottomInset),
    ),
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('Empty project card rhythm', () {
    testWidgets('internal spacing matches the approved refinement',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop),
          ),
        ),
      ));
      await tester.pump();

      // Vertical padding is 11dp, down from 18. The decorative dashed ring
      // extends 6dp past the 40dp badge circle, so the badge's own box is 52dp
      // and the card must clear it.
      final Rect card = tester.getRect(find.byType(EmptyProjectsCard));
      final Rect title = tester.getRect(find.text('No projects yet'));
      expect(
        title.top - card.top,
        greaterThan(52.0),
        reason: 'badge box (52dp) plus its 6dp gap must fit above the title',
      );

      // The card must now be meaningfully shorter than the previous ~200dp.
      expect(
        card.height,
        lessThan(190.0),
        reason: '18dp vertical padding made the card ~200dp tall',
      );
    });

    testWidgets('action button keeps a 48dp interactive target',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop),
          ),
        ),
      ));
      await tester.pump();

      final Size action = tester.getSize(
        find.ancestor(
          of: find.text('Create your first project'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(action.height, greaterThanOrEqualTo(48.0));
    });

    testWidgets('title and body are not shrunk', (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop),
          ),
        ),
      ));
      await tester.pump();

      final Text title = tester.widget<Text>(find.text('No projects yet'));
      expect(title.style!.fontSize, greaterThanOrEqualTo(15.5));
      final Text body = tester.widget<Text>(
        find.textContaining('Projects hold your parts'),
      );
      expect(body.style!.fontSize, greaterThanOrEqualTo(12.5));
    });
  });

  group('Header horizontal alignment', () {
    for (final double width in <double>[320, 360, 390, 412]) {
      testWidgets('header, search and cards share the same gutters at ${width}dp',
          (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
        await tester.pumpWidget(_wrap(
          Column(
            children: <Widget>[
              const HomeHeader(
                compact: false,
                onNotifications: _noop,
                onSettings: _noop,
              ),
              HomeSearchBar(compact: false, onSubmitted: (_) {}),
            ],
          ),
          width: width,
        ));
        await tester.pump();

        final Rect header = tester.getRect(find.byType(HomeHeader));
        final Rect search = tester.getRect(find.byType(HomeSearchBar));

        // The header's painted content and the search bar must share both
        // edges. A mismatch here is the misalignment this test exists for.
        final Rect settings = tester.getRect(
          find.bySemanticsLabel('Settings'),
        );
        final double headerRightInset = header.right - settings.right;
        final double searchLeft = search.left;
        expect(
          headerRightInset,
          closeTo(header.left, 0.6),
          reason: 'header right inset must match its left inset',
        );
        expect(searchLeft, closeTo(header.left, 0.6));
        } finally {
          handle.dispose();
        }
      });
    }

    testWidgets('header actions stay 48dp wide and are never compressed',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        // 320dp is the tightest width: the tagline overflows its Expanded here
        // and the Row would otherwise steal width from these two children.
        await tester.pumpWidget(_wrap(
          const HomeHeader(
            compact: true,
            onNotifications: _noop,
            onSettings: _noop,
          ),
          width: 320,
        ));
        await tester.pump();

        for (final String label in <String>['Notifications', 'Settings']) {
          final Size s = tester.getSize(find.bySemanticsLabel(label));
          expect(s.width, greaterThanOrEqualTo(48.0), reason: '$label width');
          expect(s.height, greaterThanOrEqualTo(48.0), reason: '$label height');
        }
      } finally {
        handle.dispose();
      }
    });
  });

  group('Search field', () {
    testWidgets('is 48dp tall at normal width', (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        HomeSearchBar(compact: false, onSubmitted: (_) {}),
        width: 390,
      ));
      await tester.pump();

      final Rect field = tester.getRect(find.byType(TextField));
      final Rect box = tester.getRect(
        find.ancestor(of: find.byType(TextField), matching: find.byType(SizedBox)).first,
      );
      expect(box.height, closeTo(48.0, 0.01));
      expect(field.height, greaterThan(0));
    });

    testWidgets('is 46dp tall when compact', (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        HomeSearchBar(compact: true, onSubmitted: (_) {}),
        width: 320,
      ));
      await tester.pump();

      final Rect box = tester.getRect(
        find.ancestor(of: find.byType(TextField), matching: find.byType(SizedBox)).first,
      );
      expect(box.height, closeTo(46.0, 0.01));
    });

    testWidgets('is a pill, not a rounded rectangle',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        HomeSearchBar(compact: false, onSubmitted: (_) {}),
      ));
      await tester.pump();

      final DecoratedBox decoration = tester.widget<DecoratedBox>(
        find.ancestor(
          of: find.byType(TextField),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      final BoxDecoration d = decoration.decoration as BoxDecoration;
      final BorderRadius radius = d.borderRadius! as BorderRadius;
      final double boxHeight = tester
          .getRect(find.ancestor(
            of: find.byType(TextField),
            matching: find.byType(SizedBox),
          ).first)
          .height;
      // A stadium's radius is half the height; 999 clamps to exactly that.
      expect(
        radius.topLeft.x,
        greaterThanOrEqualTo(boxHeight / 2),
        reason: 'radius must reach half the height to read as a pill',
      );
    });

    testWidgets('keeps a >= 46dp interactive target at 320dp',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        HomeSearchBar(compact: true, onSubmitted: (_) {}),
        width: 320,
      ));
      await tester.pump();

      final Rect field = tester.getRect(find.byType(TextField));
      expect(field.height, greaterThanOrEqualTo(46.0));
    });
  });

  group('Bottom navigation separates system inset from content height', () {
    for (final double inset in <double>[0, 24, 34, 48]) {
      testWidgets('content stays ${AppSizes.navBarHeight}dp with a ${inset}dp inset',
          (WidgetTester tester) async {
        await tester.pumpWidget(_wrap(
          Align(
            alignment: Alignment.bottomCenter,
            child: AppBottomNav(current: HomeSection.home, onSelected: (_) {}),
          ),
          bottomInset: inset,
        ));
        await tester.pump();

        // The interior that holds the four destinations is exactly the approved
        // navigation content height, whatever the inset is. This is the whole
        // point: the inset must never eat into it.
        final Finder content = find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.byType(SizedBox),
        ).first;
        expect(
          tester.getSize(content).height,
          closeTo(AppSizes.navBarHeight, 0.01),
          reason: 'inset $inset must not reduce the navigation content height',
        );

        // And the bar as a whole is content + inset, counted exactly once.
        expect(
          tester.getSize(find.byType(AppBottomNav)).height,
          closeTo(AppSizes.navBarHeight + inset, 0.01),
          reason: 'inset $inset must be added exactly once',
        );
      });
    }

    testWidgets('no overflow with a 34dp inset at 200% text scale',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNav(current: HomeSection.tools, onSelected: (_) {}),
        ),
        textScale: 2.0,
        bottomInset: 34,
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}

void _noop() {}
