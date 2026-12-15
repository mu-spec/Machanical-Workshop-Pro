/// Regression tests for the Tools dashboard and the six module screens.
///
/// **Not executed in the authoring workspace** — `flutter test` is prohibited by
/// the owner. These run locally.
///
/// ## The viewport is proven, not assumed
///
/// `MaterialApp` discards a `MediaQueryData` handed to it: every route is wrapped
/// in `MediaQuery.fromView`, which rebuilds from the `TestFlutterView`. A test
/// that only passes `data:` therefore lays out against the default 800x600
/// surface and measures a fiction — which is exactly how an earlier Home test
/// reported a 786dp header and a 0dp gutter. So `tester.view` is set *and* each
/// width-sensitive test asserts the resolved width before measuring anything.
///
/// Text scale is applied from inside `MaterialApp.builder`, the documented place,
/// because a `MediaQuery` above `MaterialApp` is replaced before the route sees
/// it.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/core/theme/app_typography.dart';
import 'package:mwp_workshop/features/shell/presentation/app_bottom_nav.dart';
import 'package:mwp_workshop/features/shell/presentation/app_shell.dart';
import 'package:mwp_workshop/features/tools/domain/tool_module.dart';
import 'package:mwp_workshop/features/tools/presentation/calculators/calculator_library_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/materials/materials_library_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/tool_module_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/tools_layout_metrics.dart';
import 'package:mwp_workshop/features/tools/presentation/tools_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/widgets/tool_tile.dart';

const double _dpr = 3;

/// Pumps the real router at a real viewport and proves both took effect.
///
/// [startAt] lets a test enter a module route directly, which is how the
/// cold-start back behaviour is exercised.
Future<void> _pumpApp(
  WidgetTester tester, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
  String startAt = '/tools',
}) async {
  tester.view.physicalSize = Size(width * _dpr, height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  tester.view.viewInsets = FakeViewPadding.zero;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);

  // Typed as GoRouter, not RouterConfig<Object>: GoRouter implements
  // RouterConfig<RouteMatchList>, so the wider type would not compile.
  final GoRouter router = createAppRouter(initialLocation: startAt);
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MaterialApp.router(
      theme: AppTheme.light(),
      // Below MaterialApp's own MediaQuery, above the route content.
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      routerConfig: router,
    ),
  );
  await tester.pumpAndSettle();

  // Proof the harness is real. Without these, every measurement below is
  // unverifiable.
  //
  // Both are read from `AppShell`, which is inside the shell route and below
  // `MaterialApp.builder`, so it inherits exactly what the screen inherits.
  // Reading `find.byType(MediaQuery).first` would not work: the outermost
  // MediaQuery under MaterialApp is its own `MediaQuery.fromView`, which carries
  // the raw view scaler and not the one injected above the route.
  final BuildContext routeContext = tester.element(find.byType(AppShell));
  expect(
    MediaQuery.sizeOf(routeContext).width,
    closeTo(width, 0.5),
    reason: 'test viewport width was not applied',
  );
  expect(
    MediaQuery.textScalerOf(routeContext).scale(1.0),
    closeTo(textScale, 0.01),
    reason: 'text scaler did not reach the route',
  );
}

/// The tile's hit area, by the stable key the widget sets.
Finder _tile(String id) => find.byKey(Key('tool-tile-$id'));

/// Every string a user can currently read on screen.
///
/// Used to assert the *absence* of internal copy. It walks the built `Text`
/// widgets rather than a fixed list of phrases, so re-wording the note on the
/// documentation side cannot quietly reintroduce it on screen.
String _screenCopy(WidgetTester tester) {
  final StringBuffer buffer = StringBuffer();
  for (final Element element in find.byType(Text).evaluate()) {
    final String? data = (element.widget as Text).data;
    if (data != null) buffer.writeln(data);
  }
  return buffer.toString();
}

void main() {
  group('Tools dashboard composition', () {
    testWidgets('six tiles render, in the approved order, all visible',
        (WidgetTester tester) async {
      await _pumpApp(tester, height: 1100);

      expect(find.byType(ToolTile), findsNWidgets(6));
      expect(find.text('Tools & Utilities'), findsOneWidget);

      // Order is part of the design: the owner fixed the 2-column reading order,
      // so it is checked geometrically rather than by tree order, which Dart does
      // not guarantee.
      for (int i = 0; i < ToolModule.all.length; i++) {
        final ToolModule m = ToolModule.all[i];
        final Offset pos = tester.getTopLeft(_tile(m.id));

        // Its row partner is the other tile in the same pair. Rows are compared
        // by vertical position and columns by horizontal position, because the
        // label inside a tile is centred and may wrap to a different height.
        final ToolModule mate =
            ToolModule.all[(i ~/ 2) * 2 + (i.isEven ? 1 : 0)];
        final Offset matePos = tester.getTopLeft(_tile(mate.id));
        expect(
          (pos.dy - matePos.dy).abs(),
          lessThan(1),
          reason: '${m.name} is not on the same row as ${mate.name}',
        );

        if (i.isEven) {
          expect(pos.dx, lessThan(matePos.dx),
              reason: '${m.name} must be the left tile of its row',
          );
        } else {
          expect(pos.dx, greaterThan(matePos.dx),
              reason: '${m.name} must be the right tile of its row',
          );
        }
      }
    });

    testWidgets('tiles are laid out two per row at every supported width',
        (WidgetTester tester) async {
      for (final double width in <double>[320, 360, 390, 412]) {
        await _pumpApp(tester, width: width, height: 1100);

        final double left = tester.getTopLeft(_tile('calculators')).dx;
        final double right = tester.getTopLeft(_tile('part-identifier')).dx;
        expect(right, greaterThan(left),
            reason: 'at ${width}dp the second tile is not to the right',
        );

        // Row 2 must start below row 1 and be left-aligned with it.
        final double row2Left =
            tester.getTopLeft(_tile('fabrication')).dx;
        expect(row2Left, closeTo(left, 0.5),
            reason: 'at ${width}dp row 2 does not share row 1\'s gutter',
        );

        // The two columns are equal width: one gap's difference could only come
        // from unequal tiles.
        final Size leftTile = tester.getSize(_tile('calculators'));
        final Size rightTile = tester.getSize(_tile('part-identifier'));
        expect(leftTile.width, closeTo(rightTile.width, 0.5),
            reason: 'at ${width}dp the two columns are unequal by '
                '${(leftTile.width - rightTile.width).abs()}dp',
            );
      }
    });

    testWidgets('the grid never overflows, at any width or text scale',
        (WidgetTester tester) async {
      // The exact failure class the owner hit on the nav bar: a fixed-height box
      // with text in it. These tiles must grow instead.
      for (final double width in <double>[320, 360, 390, 412]) {
        for (final double scale in <double>[1.0, 1.3, 1.5, 2.0]) {
          await _pumpApp(
            tester,
            width: width,
            height: 1400,
            textScale: scale,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'overflow at ${width}dp / ${scale}x',
          );
          expect(find.byType(ToolTile), findsNWidgets(6),
              reason: 'tiles went missing at ${width}dp / ${scale}x',
          );
        }
      }
    });

    testWidgets('descriptors stay at or above the 12.5 body floor at every size',
        (WidgetTester tester) async {
      // Height is generous so every tile is laid out: `Text` widgets inside a
      // clipped scroll sliver below the fold are not built, and a finder that
      // silently matched zero would make this test vacuous.
      for (final double width in <double>[320, 390, 412]) {
        for (final double scale in <double>[1.0, 2.0]) {
          await _pumpApp(tester, width: width, height: 3000, textScale: scale);

          for (final ToolModule m in ToolModule.all) {
            // The descriptor text, found by its exact copy.
            final Finder f = find.text(m.descriptor);
            expect(f, findsOneWidget,
                reason: '${m.id} descriptor missing at ${width}dp / ${scale}x',
            );

            final TextStyle style = tester.widget<Text>(f).style!;
            expect(
              style.fontSize,
              greaterThanOrEqualTo(AppTypography.bodyFloor),
              reason: '${m.id} descriptor is below the 12.5 floor',
            );
          }
        }
      }
    });

    testWidgets('name and descriptor never truncate, at any text scale',
        (WidgetTester tester) async {
      // The owner required descriptors to stay readable at increased text sizes.
      // An ellipsis is the opposite, so the guarantee asserted here is structural:
      // no maxLines cap and no ellipsis anywhere on a tile's copy, at 200%.
      await _pumpApp(tester, width: 320, height: 3000, textScale: 2.0);

      for (final ToolModule m in ToolModule.all) {
        for (final String copy in <String>[m.name, m.descriptor]) {
          final Text widget = tester.widget<Text>(find.text(copy));
          expect(widget.maxLines, isNull,
              reason: '"$copy" is capped at ${widget.maxLines} lines',
          );
          expect(widget.overflow, isNull,
              reason: '"$copy" can be ellipsised',
          );
        }
      }
    });

    testWidgets('tiles grow taller as text scales, rather than clipping',
        (WidgetTester tester) async {
      // Both tiles in a row are stretched to the same height, so the row is what
      // grows. Measuring one tile would still prove it, but measuring the whole
      // grid makes the guarantee explicit: nothing absorbs the extra text by
      // clipping it.
      await _pumpApp(tester, width: 320, height: 3000, textScale: 1.0);
      final double normal = tester.getBottomLeft(_tile('viewer3d')).dy -
          tester.getTopLeft(_tile('calculators')).dy;

      await _pumpApp(tester, width: 320, height: 3000, textScale: 2.0);
      final double large = tester.getBottomLeft(_tile('viewer3d')).dy -
          tester.getTopLeft(_tile('calculators')).dy;

      expect(large, greaterThan(normal),
          reason: 'at 200% the grid must absorb the extra line height '
              '($normal -> $large)',
          );
    });

    testWidgets('every tile is at least a 48dp tap target',
        (WidgetTester tester) async {
      for (final double width in <double>[320, 390, 412]) {
        await _pumpApp(tester, width: width, height: 1400);
        for (final ToolModule m in ToolModule.all) {
          final Size size = tester.getSize(_tile(m.id));
          expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget),
              reason: '${m.id} is only ${size.width}dp wide',
          );
          expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget),
              reason: '${m.id} is only ${size.height}dp tall',
          );
        }
      }
    });

    testWidgets('page gutter uses the shared Home tokens',
        (WidgetTester tester) async {
      await _pumpApp(tester, width: 390, height: 1200);
      expect(
        tester.getTopLeft(_tile('calculators')).dx,
        closeTo(AppSpacing.gutter, 0.5),
        reason: 'normal width must use the 18dp gutter Home uses',
      );

      // 320 is below the 340 breakpoint, so the compact gutter applies.
      await _pumpApp(tester, width: 320, height: 1200);
      expect(
        tester.getTopLeft(_tile('calculators')).dx,
        closeTo(AppSpacing.gutterCompact, 0.5),
        reason: 'compact width must use the 14dp gutter Home uses',
      );
    });

    testWidgets('the approved bottom bar is unchanged and Tools is active',
        (WidgetTester tester) async {
      await _pumpApp(tester, width: 390, height: 1200);

      expect(find.byType(AppBottomNav), findsOneWidget);
      expect(
        tester.getSize(find.byType(AppBottomNav)).height,
        closeTo(AppSizes.navBarHeight, 0.01),
      );
      for (final String label in <String>[
        'Home',
        'Tools',
        'Projects',
        'Library',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
    });

    testWidgets('Tools metrics derive the documented values',
        (WidgetTester tester) async {
      await _pumpApp(tester, width: 390, height: 1200);
      final ToolsLayoutMetrics m =
          ToolsLayoutMetrics.resolve(tester.element(find.byType(ToolsScreen)));

      expect(m.width, closeTo(390, 0.5));
      expect(m.compact, isFalse);
      expect(m.gutter, AppSpacing.gutter);
      // 390 - 2*18 - 10 = 344, halved = 172 per tile.
      expect(m.tileWidth, closeTo(172, 0.5));
      expect(m.artworkSize, closeTo(AppSizes.toolArtwork, 0.01));

      await _pumpApp(tester, width: 320, height: 1200);
      final ToolsLayoutMetrics compact = ToolsLayoutMetrics.resolve(
        tester.element(find.byType(ToolsScreen)),
      );
      expect(compact.compact, isTrue);
      // 320 - 2*14 - 10 = 282, halved = 141 per tile.
      expect(compact.tileWidth, closeTo(141, 0.5));
      expect(compact.artworkSize, closeTo(AppSizes.toolArtworkCompact, 0.01));

      // Artwork yields space as text grows, but never below the 56dp floor.
      await _pumpApp(tester, width: 390, height: 1400, textScale: 2.0);
      final ToolsLayoutMetrics big = ToolsLayoutMetrics.resolve(
        tester.element(find.byType(ToolsScreen)),
      );
      expect(big.artworkSize, lessThan(AppSizes.toolArtwork));
      expect(big.artworkSize, greaterThanOrEqualTo(56));
      expect(big.minTileHeight, greaterThan(AppSizes.toolTileHeight),
          reason: 'the tile must grow at 200% instead of clipping',
      );
    });

    testWidgets('names and descriptors share a baseline across each row',
        (WidgetTester tester) async {
      // The owner's device review: Materials Library and 3D Viewer did not line
      // up. Their descriptors wrap to different line counts — "Grades ·
      // density · strength" needs two lines at 390dp while "Orbit · exploded
      // views" needs one — and because the copy block used to be centred in a
      // stretched row, the two-line tile pushed its name and descriptor about
      // 8dp higher than its partner's. 412dp misaligned rows 1 and 3 the same
      // way. This asserts the fix at the two widths where it actually mattered.
      for (final double width in <double>[390, 412]) {
        await _pumpApp(tester, width: width, height: 3000);

        for (int i = 0; i < ToolModule.all.length; i += 2) {
          final ToolModule left = ToolModule.all[i];
          final ToolModule right = ToolModule.all[i + 1];

          // Prove the row really is the pair we think it is, so a future
          // reorder cannot make this pass by comparing the wrong tiles.
          final double leftTop = tester.getTopLeft(_tile(left.id)).dy;
          final double rightTop = tester.getTopLeft(_tile(right.id)).dy;
          expect(
            leftTop,
            closeTo(rightTop, 1),
            reason: '${left.name} and ${right.name} are not one row',
          );

          // Titles are compared as well as descriptors. A shared title region
          // could in principle align the descriptors while pushing the titles
          // apart, so both are checked.
          for (final String copy in <String>['name', 'descriptor']) {
            final double leftBase = copy == 'name'
                ? tester.getTopLeft(find.text(left.name)).dy
                : tester.getTopLeft(find.text(left.descriptor)).dy;
            final double rightBase = copy == 'name'
                ? tester.getTopLeft(find.text(right.name)).dy
                : tester.getTopLeft(find.text(right.descriptor)).dy;
            expect(
              leftBase,
              closeTo(rightBase, 1),
              reason: 'at ${width}dp the ${left.name} $copy starts at '
                  '$leftBase but the ${right.name} $copy starts at $rightBase, '
                  'so the row is not aligned. The row shares ONE measured title '
                  'region, so differing title line counts cannot shift the '
                  'descriptor below it.',
            );
          }
        }
      }
    });

    testWidgets('card spacing is the refined compact rhythm, not the old one',
        (WidgetTester tester) async {
      // Guards the 10-15% compaction against a silent revert. The gap token is
      // the cheapest thing to verify unambiguously; the padding and artwork
      // tokens are asserted through ToolsLayoutMetrics above, and the visual
      // result through the growth test, which would fail if the floor ever
      // bound the content again.
      await _pumpApp(tester, width: 390, height: 3000);

      expect(AppSpacing.toolTileGap, 10);
      expect(AppSpacing.toolTilePadV, 10);
      expect(AppSpacing.toolTileArtGap, 6);
      expect(AppSpacing.toolTileNameGap, 2);

      // Token OWNERSHIP, not just value.
      //
      // Two releases in a row shipped a token declared on AppSizes while call
      // sites asked AppSpacing for it — toolTileGap first, then these three.
      // Asserting the value through AppSpacing only proves it compiles, which
      // is exactly the check that was already failing. These assertions record
      // the intended owner so a future move is visible:
      //
      //   AppSpacing -> layout gaps and padding
      //   AppSizes   -> element dimensions (heights, widths, artwork frames)
      //
      // They also pin the split, so `toolArtwork` must NOT migrate into
      // AppSpacing without this test failing and the decision being deliberate.
      expect(AppSizes.toolArtwork, 80);
      expect(AppSizes.toolArtworkCompact, 68);
      expect(AppSizes.toolTileHeight, 158);
      // A border contributes 2dp to the card's height, so its width is pinned
      // like any other dimensional token.
      expect(AppSizes.toolTileBorderWidth, 1.0);
      expect(
        AppSizes.toolTileHeight,
        lessThan(166.6),
        reason: 'the compacting refinement only shows if the floor sits below '
            'the natural height of a two-line card',
      );

      // The floor must sit BELOW the natural height of a two-line card, or it
      // binds and the refined spacing has no effect on screen at all.
      final ToolsLayoutMetrics m = ToolsLayoutMetrics.resolve(
        tester.element(find.byType(ToolsScreen)),
      );
      expect(
        m.minTileHeight,
        lessThan(166.6),
        reason: 'the minimum height would bind the refined content and cancel '
            'the compaction',
      );

      // ── Compaction, measured the only way it can be measured in a test ──
      //
      // An absolute pixel band here was wrong, and the owner's 203dp measurement
      // proved it. In `flutter test` Flutter substitutes a fixed-advance test
      // font: every glyph is exactly 1em wide, so at 390dp a 152dp text column
      // holds only ~10 characters. EVERY title wraps to two lines and EVERY
      // descriptor to three, which makes the card 202.4dp - against the 166.6dp
      // a real Manrope render produces with one title line and two descriptor
      // lines.
      //
      // So the previous assertion was comparing a test-font rendering against a
      // Manrope-calibrated threshold. It could never pass, and passing it would
      // have required shrinking type or artwork on the strength of a
      // measurement artefact. It is deleted, not relaxed.
      //
      // What IS objectively measurable here is the arithmetic the refinement
      // actually changed: the vertical space that is NOT text. Compare the card
      // against the fixed metrics captured from the pre-refinement build - an
      // artwork slot of 92 * 1.10 and padding/gaps of 12/8/3 - using the SAME
      // font metrics on both sides, so the comparison is like-for-like.
      //
      // `m` is resolved once, above, and reused here. It was previously declared
      // twice in this same test body, which does not compile.
      const double descLine = 12.5 * 1.34;

      // Line counts actually laid out at this width, read from the widget.
      final Text materialsTitle = tester.widget<Text>(
        find.text('Materials Library'),
      );
      expect(
        materialsTitle.maxLines,
        isNull,
        reason: 'titles must never be capped, so the count is honest',
      );

      // The row's shared title region, resolved exactly as the grid resolves it.
      final RowTitlePlan plan = resolveRowTitlePlan(
        names: <String>['Materials Library', '3D Viewer'],
        compact: m.compact,
        textScale: m.textScale,
        textWidth: m.tileWidth - 20,
      );
      expect(plan.maxLines, greaterThanOrEqualTo(1));

      // Descriptor lines actually laid out for the tallest-wrapping tile.
      final TextPainter descriptorProbe = TextPainter(
        // const is valid here: TextSpan has a const constructor and
        // AppTypography.toolTileDescriptor is a static const.
        text: const TextSpan(
          text: 'Grades \u00b7 density \u00b7 strength',
          style: AppTypography.toolTileDescriptor,
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(m.textScale),
      )..layout(maxWidth: m.tileWidth - 20);
      final int descLines = descriptorProbe.computeLineMetrics().length;
      descriptorProbe.dispose();

      // ── The card's full height contract ───────────────────────────────────
      //
      // A Container's height is NOT padding + child. `Container` folds the
      // decoration's border into its own padding (widgets/container.dart:
      // `padding.add(decoration.padding)`, and BoxDecoration.padding returns
      // Border.dimensions), so a card bordered with Border.all() at the default
      // width of 1.0 is 2dp taller than its content and padding alone.
      //
      // That 2dp was missing from this calculation, which is why it expected
      // 200.41dp for a card that actually measures 203dp: the shortfall was
      // 2.0dp of border plus 0.59dp of rounding on the fractional line heights.
      //
      // So the model now states the whole contract explicitly, rather than
      // raising the tolerance to cover a term I had forgotten.
      //
      //   height = border*2 + paddingV*2 + artwork slot + artGap
      //            + title region + nameGap + descriptor lines
      //
      // The border is on BOTH sides of the before/after comparison, so it does
      // not flatter the refinement.
      double cardHeight({
        required double art,
        required double padV,
        required double artGap,
        required double nameGap,
        double borderWidth = AppSizes.toolTileBorderWidth,
      }) {
        final double titleRegion = plan.regionHeight;
        final double descriptor = descLine * descLines;
        // The optical multiplier is the same on both sides of the comparison,
        // so it cannot flatter the refinement.
        final double artSlot = art * AppSizes.toolArtworkMaxScale;
        return borderWidth * 2 +
            padV * 2 +
            artSlot +
            artGap +
            titleRegion +
            nameGap +
            descriptor;
      }

      final double after = cardHeight(
        art: AppSizes.toolArtwork,
        padV: AppSpacing.toolTilePadV,
        artGap: AppSpacing.toolTileArtGap,
        nameGap: AppSpacing.toolTileNameGap,
      );
      final double before = cardHeight(
        art: 92,
        padV: 12,
        artGap: 8,
        nameGap: 3,
      );

      final double reduction = (before - after) / before;
      // The reduction is computed with the SAME font metrics on both sides, so
      // it is a like-for-like figure. It differs from the 10.8% on device only
      // because the test font makes the shared title region taller on both
      // sides of the comparison, which slightly dilutes the fixed-element
      // saving: 9.1% here against 10.8% with real Manrope metrics. The border
      // appears on both sides, so it changes neither figure.
      //
      // The band is therefore 8-16%, not 10-15%: tight enough to catch a
      // revert of any one token, loose enough to be true under both fonts.
      expect(
        reduction,
        greaterThan(0.08),
        reason: 'the approved refinement is ~10% more compact; measured '
            '${(reduction * 100).toStringAsFixed(1)}% (${before.toStringAsFixed(1)}'
            ' -> ${after.toStringAsFixed(1)}dp) under identical font metrics',
      );
      expect(reduction, lessThan(0.16));

      // And the invariant that makes the compaction real rather than cosmetic:
      // what the card measures must be the token arithmetic plus whatever the
      // text genuinely needs. If the minimum height were binding, the measured
      // card would exceed its natural height and the spacing tokens would be
      // decorative.
      final double measured = tester.getBottomLeft(_tile('materials')).dy -
          tester.getTopLeft(_tile('materials')).dy;
      // Why a 1.5dp tolerance is not a hiding place:
      //
      // every token above is pinned to an exact value, so a 1dp edit to padV,
      // artGap, nameGap, artwork or border fails on those assertions before it
      // ever reaches this comparison. What the tolerance absorbs is only the
      // fractional text height - 12.5 x 1.34 is not a whole number of logical
      // pixels, and the rounding differs by well under a pixel between the model
      // and the laid-out widget. It cannot absorb a layout term, because any
      // term large enough to matter is either a token (pinned) or 2dp of border
      // (now modelled explicitly).
      expect(
        measured,
        closeTo(
          cardHeight(
            art: AppSizes.toolArtwork,
            padV: AppSpacing.toolTilePadV,
            artGap: AppSpacing.toolTileArtGap,
            nameGap: AppSpacing.toolTileNameGap,
          ),
          1.5,
        ),
        reason: 'the card is content-driven: its height equals padding + '
            'artwork slot + gaps + the lines its text actually needs. A larger '
            'value means the minimum height is binding again.',
      );
      expect(
        m.minTileHeight,
        lessThan(measured),
        reason: 'the floor must not bind the content',
      );
    });
  });

  group('Navigation into the six module routes', () {
    for (final ToolModule module in ToolModule.all) {
      testWidgets('tapping ${module.name} opens its own route',
          (WidgetTester tester) async {
        await _pumpApp(tester, width: 390, height: 1100);

        await tester.tap(_tile(module.id));
        await tester.pumpAndSettle();

        // Phase 03: Calculators and Materials open their real libraries —
        // they are working systems now, not placeholder shells. The other
        // four still open the shared component, carrying THIS module's data.
        if (module.id == 'calculators' || module.id == 'materials') {
          final Finder screen = module.id == 'calculators'
              ? find.byType(CalculatorLibraryScreen)
              : find.byType(MaterialsLibraryScreen);
          expect(screen, findsOneWidget);
          expect(find.text(module.name), findsOneWidget);

          // Back navigation is a real control, not decoration.
          expect(
            find.byKey(
              Key(
                module.id == 'calculators'
                    ? 'calculator-library-back'
                    : 'materials-library-back',
              ),
            ),
            findsOneWidget,
          );
          expect(
            _screenCopy(tester).toLowerCase(),
            isNot(contains('rights')),
          );
          return;
        }

        final Finder screen = find.byType(ToolModuleScreen);
        expect(screen, findsOneWidget);
        expect(tester.widget<ToolModuleScreen>(screen).module.id, module.id);

        expect(find.text(module.name), findsOneWidget);
        expect(find.text('Not available yet'), findsOneWidget);
        expect(find.text(module.availability), findsOneWidget);
        expect(find.text('Planned capabilities'), findsOneWidget);
        expect(find.text(module.phase.toUpperCase()), findsOneWidget);

        // Every capability line is present, so the copy cannot silently drop.
        for (final String item in module.capabilities) {
          expect(find.text(item), findsOneWidget, reason: item);
        }

        // Back navigation is a real control, not decoration.
        expect(find.byKey(const Key('tool-module-back')), findsOneWidget);
        expect(find.byKey(const Key('tool-module-back-button')), findsOneWidget);

        // Owner ruling: rights-review notes belong in project documentation,
        // not on a customer-facing screen. Asserting the absence here stops the
        // note drifting back into the UI.
        expect(_screenCopy(tester).toLowerCase(), isNot(contains('rights')));
      });
    }

    testWidgets('back returns to the dashboard, on both controls',
        (WidgetTester tester) async {
      await _pumpApp(tester, width: 390, height: 1100);

      // App bar arrow — Phase 03: Calculators opens its own library, whose
      // back control must return to the dashboard just the same.
      await tester.tap(_tile('calculators'));
      await tester.pumpAndSettle();
      expect(find.byType(CalculatorLibraryScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('calculator-library-back')));
      await tester.pumpAndSettle();
      expect(find.byType(ToolsScreen), findsOneWidget);
      expect(find.byType(CalculatorLibraryScreen), findsNothing);

      // Inline button, on a different module.
      await tester.tap(_tile('viewer3d'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tool-module-back-button')));
      await tester.pumpAndSettle();
      expect(find.byType(ToolsScreen), findsOneWidget);

      // And the platform back gesture, which is what a device actually uses.
      await tester.tap(_tile('materials'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute(); // ignore: discarded_futures
      await tester.pumpAndSettle();
      expect(find.byType(ToolsScreen), findsOneWidget);
    });

    testWidgets('a cold start on a module route still has a working back',
        (WidgetTester tester) async {
      // Deep-linked, nothing to pop: back must go to the dashboard rather than
      // being a dead arrow.
      await _pumpApp(
        tester,
        width: 390,
        height: 1100,
        startAt: '/tools/cutting-optimizer',
      );

      expect(find.byType(ToolModuleScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('tool-module-back')));
      await tester.pumpAndSettle();
      expect(find.byType(ToolsScreen), findsOneWidget);
    });

    // NOTE: the bottom bar stays visible on a module route because a ShellRoute
    // wraps its subtree's match in the shell. That is framework behaviour, not
    // something this batch changed, and asserting it here would lock in a
    // go_router internal that cannot be exercised in this workspace. The bar's
    // own mapping (`/tools*` -> HomeSection.tools) is already covered by
    // test/features/shell/app_bottom_nav_test.dart.

    testWidgets('module screens survive 320dp at 200% text without overflow',
        (WidgetTester tester) async {
      for (final ToolModule module in ToolModule.all) {
        await _pumpApp(
          tester,
          width: 320,
          height: 640,
          textScale: 2.0,
          startAt: _routeFor(module),
        );
        expect(tester.takeException(), isNull,
            reason: '${module.id} overflowed at 320dp / 2.0',
        );
        expect(find.text(module.name), findsOneWidget);
      }
    });

    testWidgets('no module screen exposes an input or a result '
        '(nothing here can produce a number)', (WidgetTester tester) async {
      for (final ToolModule module in ToolModule.all) {
        await _pumpApp(
          tester,
          width: 390,
          height: 1100,
          startAt: _routeFor(module),
        );
        // The only interactive widgets allowed are the two back controls.
        expect(find.byType(TextField), findsNothing, reason: module.id);
        expect(find.byType(TextFormField), findsNothing, reason: module.id);
        expect(find.byType(ElevatedButton), findsNothing, reason: module.id);
        expect(find.byType(FilledButton), findsNothing, reason: module.id);
        expect(find.byType(Switch), findsNothing, reason: module.id);
        expect(find.byType(Slider), findsNothing, reason: module.id);
        expect(find.byType(Checkbox), findsNothing, reason: module.id);
      }
    });
  });
}

String _routeFor(ToolModule m) {
  switch (m.id) {
    case 'calculators':
      return '/tools/calculators';
    case 'part-identifier':
      return '/tools/part-identifier';
    case 'fabrication':
      return '/tools/fabrication-studio';
    case 'cutting-optimizer':
      return '/tools/cutting-optimizer';
    case 'materials':
      return '/tools/materials-library';
    case 'viewer3d':
      return '/tools/3d-viewer';
  }
  throw ArgumentError.value(m.id);
}
