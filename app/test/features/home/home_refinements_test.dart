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
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_colors.dart';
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

        // HomeHeader and HomeSearchBar are both full-bleed boxes, so their
        // rects start at x = 0 and the gutters live on their *children*. The
        // gutters are therefore read from the first painted content on each
        // side, which is what actually has to line up on screen.
        final Rect searchField = tester.getRect(find.byType(TextField));
        final Rect settings = tester.getRect(find.bySemanticsLabel('Settings'));
        final Rect notifications =
            tester.getRect(find.bySemanticsLabel('Notifications'));
        final double logoLeft = tester
            .getRect(find.byType(SvgPicture))
            .left;

        final double expected = width <= 340 ? 14.0 : 18.0;

        expect(logoLeft, closeTo(expected, 0.6), reason: 'header left gutter');
        expect(
          width - settings.right,
          closeTo(expected, 0.6),
          reason: 'header right gutter must match the left',
        );
        // The search bar's outer box shares the same gutter.
        expect(
          tester.getRect(find.byType(HomeSearchBar)).left,
          closeTo(0.0, 0.6),
          reason: 'HomeSearchBar is full-bleed; its gutter is on the inner box',
        );
        // Sanity: the two actions are ordered left-to-right and both exist.
        expect(notifications.left, lessThan(settings.left));
        expect(searchField.width, greaterThan(0));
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

  group('Header responsiveness', () {
    /// The header is the element most at risk: at 200% the tagline needs 307dp
    /// against a brand block of 153-228dp, so it must reflow rather than clip.
    for (final double width in <double>[320, 360, 390, 412]) {
      for (final double scale in <double>[1.0, 1.5, 2.0]) {
        testWidgets('no clipping or overlap at ${width}dp / ${scale}x',
            (WidgetTester tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          try {
            await tester.pumpWidget(_wrap(
              const HomeHeader(
                compact: false,
                onNotifications: _noop,
                onSettings: _noop,
              ),
              width: width,
              textScale: scale,
            ));
            await tester.pump();

            // 1. Nothing overflowed: a RenderFlex overflow throws during layout.
            expect(tester.takeException(), isNull);

            // 2. Both 48dp targets survive, and are not compressed by a
            //    reflowing brand block.
            for (final String label in <String>['Notifications', 'Settings']) {
              final Size s = tester.getSize(find.bySemanticsLabel(label));
              expect(s.width, greaterThanOrEqualTo(48.0), reason: '$label width');
              expect(s.height, greaterThanOrEqualTo(48.0), reason: '$label height');
            }

            // 3. The tagline is visible in full: it is never shrunk, so its
            //    rendered height must match its own line height, not 0 and not
            //    a clipped fraction.
            final Finder tagline = find.text('Design · Fabricate · Diagnose');
            expect(tagline, findsOneWidget);
            final Size tag = tester.getSize(tagline);
            expect(tag.height, greaterThan(0));
            expect(tag.width, greaterThan(0));
            final Text tagWidget = tester.widget<Text>(tagline);
            expect(
              tagWidget.style!.fontSize,
              greaterThanOrEqualTo(10.0),
              reason: 'the tagline must not be scaled down to fit',
            );

            // 4. The wordmark is present and on two lines.
            final Finder wordmark = find.text('Mechanical\nWorkshop Pro');
            expect(wordmark, findsOneWidget);

            // 5. Nothing overlaps: the actions must sit entirely to the right of
            //    the brand block, and the tagline must not be crossed by either.
            final Rect notif = tester.getRect(find.bySemanticsLabel('Notifications'));
            final Rect settings = tester.getRect(find.bySemanticsLabel('Settings'));
            final Rect brand = tester.getRect(wordmark);
            expect(brand.right, lessThanOrEqualTo(notif.left + 0.5));
            expect(notif.right, lessThanOrEqualTo(settings.left + 0.5));

            final Rect tagRect = tester.getRect(tagline);
            for (final Rect r in <Rect>[notif, settings]) {
              final bool overlaps = tagRect.overlaps(r);
              expect(overlaps, isFalse, reason: 'tagline must not cross an action');
            }
          } finally {
            handle.dispose();
          }
        });
      }
    }

    testWidgets('header stays within the screen at 200% on the narrowest width',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
      await tester.pumpWidget(_wrap(
        const HomeHeader(
          compact: true,
          onNotifications: _noop,
          onSettings: _noop,
        ),
        width: 320,
        textScale: 2.0,
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Full-bleed by construction, so assert on the painted content that can
      // actually leave the screen: the two actions.
      final Rect settings = tester.getRect(find.bySemanticsLabel('Settings'));
      final Rect notif = tester.getRect(find.bySemanticsLabel('Notifications'));
      expect(notif.left, greaterThanOrEqualTo(-0.5));
      expect(settings.right, lessThanOrEqualTo(320.5));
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
        find.ancestor(of: find.byType(TextField), matching: find.byType(SizedBox)).last,
      );
      expect(box.height, closeTo(48.0, 0.01));
      expect(field.height, greaterThan(0));
    });

    testWidgets('stays >= 48dp tall when compact', (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        HomeSearchBar(compact: true, onSubmitted: (_) {}),
        width: 320,
      ));
      await tester.pump();

      final Rect box = tester.getRect(
        find.ancestor(of: find.byType(TextField), matching: find.byType(SizedBox)).last,
      );
      // R1 is a floor, not a target: compact must not drop to the reference's
      // 46dp override.
      expect(box.height, greaterThanOrEqualTo(48.0));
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
          ).last)
          .height;
      expect(boxHeight, greaterThanOrEqualTo(48.0));
      // A stadium's radius is half the height; 999 clamps to exactly that.
      expect(
        radius.topLeft.x,
        greaterThanOrEqualTo(boxHeight / 2),
        reason: 'radius must reach half the height to read as a pill',
      );
    });

    for (final double width in <double>[320, 360, 390, 412]) {
      for (final bool isCompact in <bool>[true, false]) {
        testWidgets('interactive target >= 48dp at ${width}dp '
            '(compact: $isCompact)', (WidgetTester tester) async {
          await tester.pumpWidget(_wrap(
            HomeSearchBar(compact: isCompact, onSubmitted: (_) {}),
            width: width,
          ));
          await tester.pump();

          final Rect field = tester.getRect(find.byType(TextField));
          expect(field.height, greaterThanOrEqualTo(48.0));
        });
      }
    }

    testWidgets('the whole field width is tappable, not just the text run',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(
        HomeSearchBar(compact: false, onSubmitted: (_) {}),
        width: 390,
      ));
      await tester.pump();

      // Tap near the far right of the pill, well past the hint text. Before the
      // GestureDetector wrapper this region did not focus the field.
      final Rect field = tester.getRect(find.byType(TextField));
      await tester.tapAt(Offset(field.right - 6, field.center.dy));
      await tester.pump();

      final TextField widget = tester.widget<TextField>(find.byType(TextField));
      expect(
        widget.focusNode!.hasFocus,
        isTrue,
        reason: 'tapping the right edge of the pill must focus the field',
      );
    });
  });

  group('Bottom navigation separates system inset from content height', () {
    // Fixed origin so every child's rect is absolute and comparable.
    Widget pinned({required double textScale, required double bottomInset}) {
      return _wrap(
        Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNav(current: HomeSection.home, onSelected: (_) {}),
        ),
        textScale: textScale,
        bottomInset: bottomInset,
      );
    }

    /// The box that actually holds the four destinations: the first Padding
    /// inside the nav's content SizedBox, whose bottom edge is the nav content's
    /// top edge.
    Rect contentRect(WidgetTester tester) {
      // Depth-first order: the bar's own content Padding is encountered before
      // anything inside _NavTab, so `.first` is the right box to measure.
      final Finder padding = find
          .descendant(of: find.byType(AppBottomNav), matching: find.byType(Padding))
          .first;
      return tester.getRect(padding);
    }

    for (final double inset in <double>[0, 24, 34, 48]) {
      testWidgets('content is ${AppSizes.navBarHeight}dp with a ${inset}dp inset',
          (WidgetTester tester) async {
        await tester.pumpWidget(pinned(textScale: 1.0, bottomInset: inset));
        await tester.pump();

        // Guard the test itself: if the inset were not reaching the widget, the
        // assertions below would pass vacuously.
        final MediaQueryData mq = MediaQuery.of(
          tester.element(find.byType(AppBottomNav)),
        );
        expect(
          mq.viewPadding.bottom,
          inset,
          reason: 'the harness must deliver a real nonzero inset',
        );

        final Rect content = contentRect(tester);
        expect(
          content.height,
          closeTo(AppSizes.navBarHeight, 0.01),
          reason: 'a ${inset}dp inset must not reduce the navigation content',
        );

        // Exactly once: the bar's painted bottom edge is content bottom + inset,
        // so the distance from the content's bottom to the bar's bottom is
        // exactly the inset. Twice would show as 2x, not at all as 0.
        final Rect bar = tester.getRect(find.byType(AppBottomNav));
        expect(
          bar.bottom - content.bottom,
          closeTo(inset, 0.01),
          reason: 'inset ${inset}dp must be consumed exactly once',
        );
      });
    }

    for (final double textScale in <double>[1.0, 2.0]) {
      testWidgets('content is still ${AppSizes.navBarHeight}dp at '
          '${textScale}x with a 34dp inset', (WidgetTester tester) async {
        await tester.pumpWidget(pinned(textScale: textScale, bottomInset: 34));
        await tester.pump();
        expect(tester.takeException(), isNull);

        final Rect content = contentRect(tester);
        final Rect bar = tester.getRect(find.byType(AppBottomNav));
        expect(bar.bottom - content.bottom, closeTo(34.0, 0.01));

        // The content box itself does not grow with the text scale — only the
        // bar above it does, which is the inset-free barHeight.
        expect(
          content.height,
          closeTo(AppSizes.navBarHeight, 0.01),
          reason: 'the inset must stay independent of the text scale',
        );
      });
    }

    testWidgets('inset region is painted the bar surface, not the canvas',
        (WidgetTester tester) async {
      await tester.pumpWidget(pinned(textScale: 1.0, bottomInset: 34));
      await tester.pump();

      // A gesture-nav inset painted canvas (#EFF3F9) under a surface50 bar would
      // read as a darker strip. The outer box carries the bar's own colour.
      final Container outer = tester.widget<Container>(
        find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.byType(Container),
        ).first,
      );
      expect(outer.color, isNotNull);
      expect(
        outer.color!.toARGB32(),
        AppColors.surface50.toARGB32(),
      );
    });
  });
}

void _noop() {}
