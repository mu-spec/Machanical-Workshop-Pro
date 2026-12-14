/// Regression tests for the approved Batch 1 refinements.
///
/// Locked geometry:
///   * the 8dp gap between the last task card and the Recent Projects header
///   * the empty project card's internal rhythm and its 48dp action
///   * header/search/card horizontal alignment at every supported width
///   * the search field's pill shape and 48dp interactive target
///   * the bottom navigation's separation of system inset from content height
///
/// NOT EXECUTED in the authoring workspace (`flutter test` is prohibited).
///
/// ## The test viewport must be set explicitly
///
/// `MaterialApp` does NOT install the `MediaQueryData` you hand it. Every route
/// is wrapped in a `MediaQuery.fromView`, which rebuilds from the
/// `TestFlutterView` and silently discards the passed-in `data`. That is why an
/// earlier version of this file reported a 600dp-tall card, a 0dp gutter, a
/// 786dp-wide header and a 22dp search field: the tree was laying out against
/// the default 800x600 test surface regardless of the requested width.
///
/// The fix is at the harness level: `tester.view` is given the physical size,
/// device pixel ratio and both view insets before the first pump, and a
/// `_pumpFitted` helper pushes the logical size down to the surface the app
/// actually sees. Each test below that depends on width or inset *asserts the
/// viewport itself first*, so a broken harness fails loudly instead of
/// producing misleading measurements.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_colors.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/core/theme/app_system_ui.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/core/utils/layout_metrics.dart';
import 'package:mwp_workshop/features/home/domain/home_section.dart';
import 'package:mwp_workshop/features/home/domain/task_card_data.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/empty_projects_card.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/home_header.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/home_search_bar.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/task_card.dart';
import 'package:mwp_workshop/features/shell/presentation/app_bottom_nav.dart';

const double _dpr = 3;

/// The production Home layout, built from a *mounted* context.
///
/// The previous shim called `HomeLayoutMetrics.resolve` on a `Scaffold` element
/// found by `find.byType(Scaffold).first` BEFORE anything was pumped — so there
/// was no element to read and no viewport configured yet. Resolving inside
/// `build` fixes both: it only ever runs during a frame, after `tester.view` has
/// been set, and it inherits the real `MediaQuery`.
class HomeColumn extends StatelessWidget {
  const HomeColumn({super.key});

  @override
  Widget build(BuildContext context) {
    // Exactly what HomeScreen does, in the same order, with the same parents.
    final HomeLayoutMetrics metrics = HomeLayoutMetrics.resolve(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            HomeHeader(
              compact: metrics.compact,
              onNotifications: _noop,
              onSettings: _noop,
            ),
            HomeSearchBar(compact: metrics.compact, onSubmitted: (_) {}),
            // Production wraps the cards in this exact padding (2dp bottom, and
            // the gutter on both sides). Omitting it is what made the card edge
            // look wrong even when the card itself was correct.
            Padding(
              padding: EdgeInsets.fromLTRB(metrics.gutter, 0, metrics.gutter, 2),
              child: Column(
                children: <Widget>[
                  TaskCard(
                    data: TaskCardData.all.first,
                    compact: metrics.compact,
                    height: metrics.cardHeight,
                    artworkScale: metrics.artworkScale,
                    onTap: _noop,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reads the metrics from a context that is already mounted and laid out.
HomeLayoutMetrics _metricsOf(WidgetTester tester, Finder of, double width) {
  final HomeLayoutMetrics m = HomeLayoutMetrics.resolve(tester.element(of));
  expect(
    m.width,
    closeTo(width, 0.5),
    reason: 'metrics were not resolved for the requested width',
  );
  return m;
}

Widget _wrap(
  Widget child, {
  required double width,
  required double height,
  double textScale = 1.0,
  double bottomInset = 0,
}) {
  // The TextScaler is applied from INSIDE MaterialApp, via its builder.
  //
  // A MediaQuery placed ABOVE MaterialApp does not survive: MaterialApp
  // installs its own MediaQuery (MediaQuery.fromView) below itself, so anything
  // wrapped around it is replaced before the route sees it. That is why the
  // 150%/200% cases were previously laying out at 100%.
  //
  // `builder` runs below MaterialApp's MediaQuery and above the route content,
  // which is the documented place to adjust inherited widget data for the whole
  // app. The size/DPR come from the test view, so no size override is needed
  // here — only the scaler.
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (BuildContext context, Widget? routeChild) {
      final MediaQueryData mq = MediaQuery.of(context);
      return MediaQuery(
        data: mq.copyWith(
          textScaler: TextScaler.linear(textScale),
          padding: EdgeInsets.only(bottom: bottomInset),
          viewPadding: EdgeInsets.only(bottom: bottomInset),
        ),
        child: routeChild ?? const SizedBox.shrink(),
      );
    },
    home: Scaffold(body: child),
  );
}

/// Sets the test view *and* pumps. The surface size is the logical size, so the
/// constraints the app receives are exactly [width] x [height].
Future<void> _pumpFitted(
  WidgetTester tester,
  Widget child, {
  required double width,
  required double height,
  double textScale = 1.0,
  double bottomInset = 0,
}) async {
  tester.view.physicalSize = Size(width * _dpr, height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  tester.view.viewInsets = FakeViewPadding.zero;
  tester.view.padding = FakeViewPadding(
    bottom: (bottomInset * _dpr).roundToDouble(),
  );
  tester.view.viewPadding = FakeViewPadding(
    bottom: (bottomInset * _dpr).roundToDouble(),
  );
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    _wrap(
      child,
      width: width,
      height: height,
      textScale: textScale,
      bottomInset: bottomInset,
    ),
  );
  await tester.pump();
}

/// Fails loudly if the app is not actually laying out at [width], and that the
/// requested text scaler really reached the tested widget.
void _expectTextScale(
  WidgetTester tester,
  Finder of,
  double expected,
) {
  final BuildContext context = tester.element(of);
  expect(
    MediaQuery.textScalerOf(context).scale(1.0),
    closeTo(expected, 0.01),
    reason: 'text scaler did not reach the widget under test',
  );
}

/// Fails loudly if the app is not actually laying out at [width].
void _expectViewport(WidgetTester tester, double width, {double bottomInset = 0}) {
  expect(
    tester.view.physicalSize.width / tester.view.devicePixelRatio,
    closeTo(width, 0.5),
    reason: 'test viewport width was not applied',
  );
  final BuildContext context = tester.element(find.byType(MaterialApp));
  final MediaQueryData mq = MediaQuery.of(context);
  expect(
    mq.size.width,
    closeTo(width, 0.5),
    reason: 'the app is not laying out at the requested width',
  );
}

void main() {
  group('Empty project card rhythm', () {
    testWidgets('card wraps its content under a loose (unbounded) parent',
        (WidgetTester tester) async {
      // Home puts the card under a vertically scrolling viewport, i.e. under an
      // UNBOUNDED main axis. Column's default MainAxisSize.max is illegal
      // there, so this is the case that most needs to hold. A SingleChildScrollView
      // gives exactly that: unbounded height to its child.
      await _pumpFitted(
        tester,
        const SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(
              onCreateProject: _noop,
              key: Key('empty-unbounded'),
            ),
          ),
        ),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);
      expect(tester.takeException(), isNull);

      final Rect card = tester.getRect(
        find.byKey(const Key('empty-unbounded')),
      );

      // No absolute height limit here.
      //
      // The old `< 190` cap was derived from the approved ~174dp, which was
      // itself computed with real Manrope metrics. In the flutter_test
      // environment a bundled asset font is NOT loaded: `flutter test` uses the
      // Ahem/FlutterTest test font, whose advance width is exactly
      // fontSize x textScale. Wider glyphs wrap the body copy onto more lines
      // and re-measure the title, so 243dp is a *font-environment* difference,
      // not a layout defect. Capping the height would demand that the card
      // shrink its typography, padding or 48dp action to satisfy a number that
      // only holds on a device — which is explicitly not allowed.
      //
      // What must actually hold is that the card is content-driven and has not
      // absorbed the available space. Measure that from the content itself.
      expect(card.height, lessThan(844));

      // Scoped to the card: an unscoped byType(CustomPaint) also matches the
      // Material/Ink painters above and below it.
      final Rect badge = tester.getRect(
        find
            .descendant(
              of: find.byKey(const Key('empty-unbounded')),
              matching: find.byType(CustomPaint),
            )
            .first,
      );
      final Rect action = tester.getRect(
        find.ancestor(
          of: find.text('Create your first project'),
          matching: find.byType(InkWell),
        ).first,
      );

      // The first and last children span the content box: 11dp of approved
      // vertical padding above the badge and 11dp below the action.
      expect(badge.top - card.top, closeTo(11, 1.5));
      expect(card.bottom - action.bottom, closeTo(11, 1.5));

      // Everything between them is real content plus the fixed 6/4/8 gaps and
      // two text runs. Sum the measured parts and confirm the card adds
      // essentially nothing on top — a card that expanded to fill would show a
      // large surplus here regardless of which font wrapped the text.
      final Rect title = tester.getRect(find.text('No projects yet'));
      final Rect body = tester.getRect(find.textContaining('Projects hold'));
      final double content =
          (title.top - badge.top) +        // badge box + 6dp gap
          title.height +
          (body.top - title.bottom) +      // 4dp
          body.height +
          (action.top - body.bottom) +     // 8dp
          action.height;
      // 22dp of vertical padding (11 + 11) plus the card's 1dp top and 1dp
      // bottom border, which are drawn inside the box but are not padding and
      // are not part of any child's height.
      final double inner = card.height - 24;
      expect(
        inner - content,
        lessThan(1.5),
        reason: 'card height must equal its content, with no unused space',
      );
      expect(
        inner - content,
        greaterThan(-1.5),
        reason: 'measured children must not exceed the card',
      );
    });

    testWidgets('individual spacing values are correct, independently',
        (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop, key: Key('empty')),
          ),
        ),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);
      final Rect card = tester.getRect(find.byKey(const Key('empty')));

      // Measured against the card's own top edge rather than an overall height,
      // so this survives a change to any single value.
      final Rect title = tester.getRect(find.text('No projects yet'));
      final Rect body = tester.getRect(find.textContaining('Projects hold'));
      final Rect action = tester.getRect(
        find.ancestor(
          of: find.text('Create your first project'),
          matching: find.byType(InkWell),
        ).first,
      );

      // vertical padding 11 + badge box 52 + gap 6
      expect(title.top - card.top, closeTo(11 + 52 + 6, 1.5));
      // title -> body gap 4
      expect(body.top - title.bottom, closeTo(4, 1.5));
      // body -> action gap 8
      expect(action.top - body.bottom, closeTo(8, 1.5));
      // bottom vertical padding 11
      expect(card.bottom - action.bottom, closeTo(11, 1.5));
      expect(action.height, greaterThanOrEqualTo(48.0));
    });

    testWidgets('card is laid out at its natural height, not the viewport',
        (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop, key: Key('empty')),
          ),
        ),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);

      // A stable key address the card itself; no ancestor walking.
      final Rect card = tester.getRect(find.byKey(const Key('empty')));

      // The badge's dashed ring extends 6dp past the 40dp circle, so the badge
      // box is 52dp tall; the title must clear it plus its 6dp gap.
      final Rect title = tester.getRect(find.text('No projects yet'));
      expect(
        title.top - card.top,
        greaterThan(52.0),
        reason: 'badge box (52dp) plus its 6dp gap must fit above the title',
      );

      // The absolute height is intentionally not asserted. ~174dp is a device
      // measurement taken with the bundled Manrope face; `flutter test` lays out
      // with the FlutterTest font (advance == fontSize x textScale), which wraps
      // the body copy onto more lines and measures the same geometry ~70dp
      // taller. A fixed cap would therefore require shrinking typography,
      // padding or the 48dp action — which is not allowed.
      //
      // "Natural height, not the viewport" is what this case is actually about,
      // so assert exactly that: well clear of the 844dp surface it sits in, and
      // not collapsed. The per-value spacing test above pins the real geometry.
      expect(
        card.height,
        lessThan(844 / 2),
        reason: 'the card must size to its content, not to the viewport',
      );
      expect(
        card.height,
        greaterThan(120.0),
        reason: 'the card must not be collapsed',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('action button keeps a 48dp interactive target',
        (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop, key: Key('empty')),
          ),
        ),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);

      final Size action = tester.getSize(
        find.ancestor(
          of: find.text('Create your first project'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(action.height, greaterThanOrEqualTo(48.0));
    });

    testWidgets('title and body are not shrunk', (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: EmptyProjectsCard(onCreateProject: _noop),
          ),
        ),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);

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
          // Nothing is resolved before this point. The viewport is configured by
          // _pumpFitted first; HomeColumn resolves HomeLayoutMetrics from the
          // mounted context during the first frame, exactly as HomeScreen does.
          await _pumpFitted(
            tester,
            const HomeColumn(),
            width: width,
            height: 844,
          );
          _expectViewport(tester, width);

          final HomeLayoutMetrics metrics =
              _metricsOf(tester, find.byType(HomeColumn), width);
          final double expected = metrics.gutter;

          // The compact flag the widgets actually received must be the one the
          // production breakpoint produces for this width, not a literal.
          expect(
            metrics.compact,
            width <= 340,
            reason: 'compact comes from the 340dp breakpoint, not a constant',
          );

          // Precise finders. The logo is the only SVG in the tree; the two
          // actions are addressed by their semantics labels; the search pill by
          // its stable key; the card by type, which is unique here.
          final Rect logo = tester.getRect(find.byType(SvgPicture));
          final Rect settings = tester.getRect(find.bySemanticsLabel('Settings'));
          final Rect notifications =
              tester.getRect(find.bySemanticsLabel('Notifications'));
          final Rect pill = tester.getRect(
            find.byKey(const ValueKey<String>('home-search-pill')),
          );
          final Rect card = tester.getRect(find.byType(TaskCard));

          // 1. Header: the mark sits on the gutter, the actions mirror it.
          expect(logo.left, closeTo(expected, 0.6), reason: 'header left gutter');
          expect(
            width - settings.right,
            closeTo(expected, 0.6),
            reason: 'header right gutter must mirror the left',
          );
          expect(notifications.left, lessThan(settings.left));

          // 2. Search pill: the visible edge, not the inner editable region.
          expect(
            pill.left,
            closeTo(expected, 0.6),
            reason: 'search pill left edge must match the header gutter',
          );
          expect(
            width - pill.right,
            closeTo(expected, 0.6),
            reason: 'search pill right edge must match the header gutter',
          );

          // 3. Card: same column. TaskCard is full-bleed inside the padding
          //    HomeScreen gives it, so its own edges carry the gutter.
          expect(card.left, closeTo(expected, 0.6), reason: 'card left edge');
          expect(
            card.right,
            closeTo(width - expected, 0.6),
            reason: 'card right edge',
          );

          // 4. All three share one column: identical left edges and identical
          //    widths, so a change to any single gutter cannot pass by accident.
          expect(pill.left, closeTo(card.left, 0.01));
          expect(pill.width, closeTo(card.width, 0.01));
          expect(logo.left, closeTo(card.left, 0.6));

          expect(tester.takeException(), isNull);
        } finally {
          handle.dispose();
        }
      });
    }

    testWidgets('header actions stay 48dp wide and are never compressed',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await _pumpFitted(
          tester,
          const HomeHeader(
            compact: true,
            onNotifications: _noop,
            onSettings: _noop,
          ),
          width: 320,
          height: 844,
        );
        _expectViewport(tester, 320);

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
    for (final double width in <double>[320, 360, 390, 412]) {
      for (final double scale in <double>[1.0, 1.5, 2.0]) {
        testWidgets('no clipping or overlap at ${width}dp / ${scale}x',
            (WidgetTester tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          try {
            await _pumpFitted(
              tester,
              const HomeHeader(
                compact: false,
                onNotifications: _noop,
                onSettings: _noop,
              ),
              width: width,
              height: 844,
              textScale: scale,
            );
            _expectViewport(tester, width);
            // The scaler must actually be applied, or every case below is
            // silently asserting at 100%.
            _expectTextScale(tester, find.byType(HomeHeader), scale);

            // 1. Nothing overflowed: a RenderFlex overflow throws during layout.
            expect(tester.takeException(), isNull);

            // 2. Both 48dp targets survive and are not compressed.
            for (final String label in <String>['Notifications', 'Settings']) {
              final Size s = tester.getSize(find.bySemanticsLabel(label));
              expect(s.width, greaterThanOrEqualTo(48.0), reason: '$label width');
              expect(s.height, greaterThanOrEqualTo(48.0), reason: '$label height');
            }

            // 3. The tagline is present, rendered, and never shrunk.
            final Finder tagline = find.text('Design · Fabricate · Diagnose');
            expect(tagline, findsOneWidget);
            final Size tag = tester.getSize(tagline);
            expect(tag.height, greaterThan(0));
            expect(tag.width, greaterThan(0));
            final Text tagWidget = tester.widget<Text>(tagline);
            expect(tagWidget.style!.fontSize, greaterThanOrEqualTo(10.0));

            // 4. The wordmark is present.
            expect(find.text('Mechanical\nWorkshop Pro'), findsOneWidget);

            // 5. Nothing overlaps: the actions sit right of the brand block and
            //    the tagline is not crossed by either action.
            final Rect notif = tester.getRect(find.bySemanticsLabel('Notifications'));
            final Rect settings = tester.getRect(find.bySemanticsLabel('Settings'));
            final Rect brand = tester.getRect(find.text('Mechanical\nWorkshop Pro'));
            expect(brand.right, lessThanOrEqualTo(notif.left + 0.5));
            expect(notif.right, lessThanOrEqualTo(settings.left + 0.5));

            final Rect tagRect = tester.getRect(tagline);
            expect(
              tagRect.overlaps(notif),
              isFalse,
              reason: 'tagline must not cross the notifications action',
            );
            expect(
              tagRect.overlaps(settings),
              isFalse,
              reason: 'tagline must not cross the settings action',
            );

            // Rectangle checks alone cannot prove the painted text stayed in
            // its box. RenderParagraph tracks laid-out line count and whether
            // the text exceeded its box during layout — assert on that.
            final RenderParagraph tagPara =
                tester.renderObject<RenderParagraph>(tagline);
            expect(
              tagPara.didExceedMaxLines,
              isFalse,
              reason: 'tagline was clipped at ${width}dp / ${scale}x',
            );
            expect(tagPara.textSize.height, greaterThan(0));
            expect(
              tagPara.size.height,
              greaterThanOrEqualTo(tagPara.textSize.height - 0.5),
              reason: 'paragraph box must contain the painted lines',
            );
            expect(tagPara.size.width, lessThanOrEqualTo(width + 0.5));

            // Same for the wordmark: two lines, inside its box.
            final RenderParagraph markPara = tester.renderObject<RenderParagraph>(
              find.text('Mechanical\nWorkshop Pro'),
            );
            expect(markPara.didExceedMaxLines, isFalse);
            expect(
              markPara.size.height,
              greaterThanOrEqualTo(markPara.textSize.height - 0.5),
            );

            // 6. Everything stays on screen.
            expect(notif.left, greaterThanOrEqualTo(-0.5));
            expect(settings.right, lessThanOrEqualTo(width + 0.5));
          } finally {
            handle.dispose();
          }
        });
      }
    }
  });

  group('Search field', () {
    testWidgets('is a pill at least 48dp tall at normal width',
        (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        HomeSearchBar(compact: false, onSubmitted: (_) {}),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);

      // The outer pill is the interactive surface; the inner TextField is the
      // editable region and is legitimately shorter. Measure the pill.
      final Rect box = tester.getRect(
        find.byKey(const ValueKey<String>('home-search-pill')),
      );
      expect(box.height, greaterThanOrEqualTo(48.0));

      final DecoratedBox decoration = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('home-search-pill')),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      final BoxDecoration d = decoration.decoration as BoxDecoration;
      final BorderRadius radius = d.borderRadius! as BorderRadius;
      // A stadium's radius is half the height; 999 clamps to exactly that.
      expect(radius.topLeft.x, greaterThanOrEqualTo(box.height / 2));
    });

    for (final double width in <double>[320, 360, 390, 412]) {
      for (final bool isCompact in <bool>[true, false]) {
        testWidgets('interactive target >= 48dp at ${width}dp '
            '(compact: $isCompact)', (WidgetTester tester) async {
          await _pumpFitted(
            tester,
            HomeSearchBar(compact: isCompact, onSubmitted: (_) {}),
            width: width,
            height: 844,
          );
          _expectViewport(tester, width);

          // The pill is the real target — the GestureDetector with an opaque
          // hit test wraps exactly this box — so this is the box that must be
          // 48dp, not the inner editable field (whose intrinsic line box is
          // ~22dp and which the pill's padding extends past).
          final Rect pill = tester.getRect(
            find.byKey(const ValueKey<String>('home-search-pill')),
          );
          expect(pill.height, greaterThanOrEqualTo(48.0));
          expect(pill.width, greaterThan(width / 2));

          // ...and the editable region sits inside it, not outside.
          final Rect field = tester.getRect(find.byType(TextField));
          expect(pill.contains(field.topLeft), isTrue);
          expect(pill.contains(field.bottomRight), isTrue);
        });
      }
    }

    testWidgets('tapping the right edge of the pill focuses the field',
        (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        HomeSearchBar(compact: false, onSubmitted: (_) {}),
        width: 390,
        height: 844,
      );
      _expectViewport(tester, 390);

      final Rect pill = tester.getRect(
        find.byKey(const ValueKey<String>('home-search-pill')),
      );
      // Well past the hint text: this region did not focus the field before the
      // pill-wide GestureDetector was added.
      await tester.tapAt(Offset(pill.right - 6, pill.center.dy));
      await tester.pump();

      final TextField widget = tester.widget<TextField>(find.byType(TextField));
      expect(
        widget.focusNode!.hasFocus,
        isTrue,
        reason: 'tapping the right edge of the pill must focus the field',
      );
    });

    // Every region of the pill must focus the field. The previous version of
    // this test was named for the leading icon but asserted only that a
    // TextField exists, so it could never have failed.
    for (final String region in <String>[
      'leading icon',
      'upper padding',
      'lower padding',
      'trailing region',
    ]) {
      testWidgets('tapping the $region focuses the field',
          (WidgetTester tester) async {
        await _pumpFitted(
          tester,
          HomeSearchBar(compact: false, onSubmitted: (_) {}),
          width: 390,
          height: 844,
        );
        _expectViewport(tester, 390);

        final Rect pill = tester.getRect(
          find.byKey(const ValueKey<String>('home-search-pill')),
        );
        final Offset target = switch (region) {
          'leading icon' => Offset(pill.left + 20, pill.center.dy),
          'upper padding' => Offset(pill.center.dx, pill.top + 3),
          'lower padding' => Offset(pill.center.dx, pill.bottom - 3),
          _ => Offset(pill.right - 6, pill.center.dy),
        };

        await tester.tapAt(target);
        await tester.pump();

        final TextField field = tester.widget<TextField>(
          find.byType(TextField),
        );
        expect(
          field.focusNode!.hasFocus,
          isTrue,
          reason: 'tapping the $region must focus the field',
        );
      });
    }
  });

  group('Bottom navigation separates system inset from content height', () {
    // The scale travels through MediaQuery, not through AppBottomNav, so this
    // helper does not need the argument — but it stays required so callers
    // cannot forget to pass it to _pumpFitted.
    Widget pinned({required double textScale}) {
      return const Align(
        alignment: Alignment.bottomCenter,
        child: AppBottomNav(current: HomeSection.home, onSelected: _noopSection),
      );
    }

    for (final double inset in <double>[0, 24, 34, 48]) {
      testWidgets('content is ${AppSizes.navBarHeight}dp with a ${inset}dp inset',
          (WidgetTester tester) async {
        await _pumpFitted(
          tester,
          pinned(textScale: 1.0),
          width: 390,
          height: 844,
          bottomInset: inset,
        );
        _expectViewport(tester, 390, bottomInset: inset);

        // Guard: the inset really reached the widget. Without this the
        // assertions below would pass vacuously at a zero inset.
        final MediaQueryData mq = MediaQuery.of(
          tester.element(find.byType(AppBottomNav)),
        );
        expect(mq.viewPadding.bottom, closeTo(inset, 0.5));

        // Two boxes, measured independently by key.
        final Rect content = tester.getRect(
          find.byKey(const ValueKey<String>('nav-bar-content-box')),
        );
        final Rect outer = tester.getRect(
          find.byKey(const ValueKey<String>('nav-bar-inset-box')),
        );

        expect(
          content.height,
          closeTo(AppSizes.navBarHeight, 0.01),
          reason: 'a ${inset}dp inset must not reduce the navigation content',
        );
        expect(
          outer.height,
          closeTo(AppSizes.navBarHeight + inset, 0.01),
          reason: 'total must be content plus the inset, not more',
        );
        expect(
          outer.bottom - content.bottom,
          closeTo(inset, 0.01),
          reason: 'inset ${inset}dp must be consumed exactly once',
        );
      });
    }

    for (final double textScale in <double>[1.0, 2.0]) {
      testWidgets('content height responds to ${textScale}x text scale',
          (WidgetTester tester) async {
        await _pumpFitted(
          tester,
          pinned(textScale: textScale),
          width: 390,
          height: 844,
          // Without this the harness laid out at 100% and the 2.0x case was
          // silently asserting the 1.0x behaviour.
          textScale: textScale,
          bottomInset: 34,
        );
        _expectViewport(tester, 390, bottomInset: 34);
        expect(tester.takeException(), isNull);

        // Prove the scaler reached the bar before measuring anything about its
        // height, then prove the inset still arrived independently.
        expect(
          MediaQuery.textScalerOf(
            tester.element(find.byType(AppBottomNav)),
          ).scale(1.0),
          closeTo(textScale, 0.01),
          reason: 'text scaler did not reach the navigation bar',
        );
        expect(
          MediaQuery.of(tester.element(find.byType(AppBottomNav)))
              .viewPadding
              .bottom,
          closeTo(34.0, 0.5),
          reason: 'the system inset measurement must stay independent',
        );

        final Rect content = tester.getRect(
          find.byKey(const ValueKey<String>('nav-bar-content-box')),
        );
        final Rect outer = tester.getRect(
          find.byKey(const ValueKey<String>('nav-bar-inset-box')),
        );

        // At 100% the content is exactly the approved 66dp. At 200% it is
        // allowed to grow so the scaled labels fit, but the inset must remain
        // independent of that growth.
        if (textScale == 1.0) {
          expect(content.height, closeTo(AppSizes.navBarHeight, 0.01));
        } else {
          expect(
            content.height,
            greaterThan(AppSizes.navBarHeight),
            reason: 'the bar must grow with the text scale rather than clip',
          );
        }
        expect(outer.bottom - content.bottom, closeTo(34.0, 0.01));
      });
    }

    testWidgets('inset region is painted the bar surface, not the canvas',
        (WidgetTester tester) async {
      await _pumpFitted(
        tester,
        pinned(textScale: 1.0),
        width: 390,
        height: 844,
        bottomInset: 34,
      );
      _expectViewport(tester, 390, bottomInset: 34);

      // The inset region is the strip the Android navigation buttons sit on.
      //
      // It is painted with `appNavigationBarColor`, NOT with the bar's own
      // surface50. Two reasons, both from the owner's device review:
      //   * under enforced edge-to-edge the platform ignores
      //     `systemNavigationBarColor` and shows whatever the app paints, so
      //     this colour IS the button strip on a modern device;
      //   * surface50 was the same colour as the bar above it, so the strip had
      //     no defined surface and its divider was only 1.23:1 — effectively
      //     invisible. appNavigationBarColor is deliberately one step deeper.
      //
      // Asserted against the token, not a literal, so the refinement and this
      // test cannot drift apart. All the geometry assertions above are
      // untouched: the inset is still consumed exactly once, the content box is
      // still navBarHeight, and the outer box is still content + inset.
      final Container outer = tester.widget<Container>(
        find.byKey(const ValueKey<String>('nav-bar-inset-box')),
      );
      expect(outer.color, isNotNull);
      expect(outer.color!.toARGB32(), appNavigationBarColor.toARGB32());

      // And it must genuinely differ from the bar, or the strip has no surface.
      expect(
        outer.color!.toARGB32(),
        isNot(AppColors.surface50.toARGB32()),
        reason: 'the navigation strip must not collapse into the bar colour',
      );
    });
  });
}

void _noop() {}

void _noopSection(HomeSection section) {}
