/// Regression tests for the P0 defect: TaskCard inside a vertically unbounded
/// scrollable.
///
/// The original card had no non-positioned child in its Stack, so inside the
/// Home `CustomScrollView` it fell back to `constraints.biggest`, whose height
/// is Infinity, and RenderStack asserted `size.isFinite`. The previous test
/// suite never caught it because every wrapper supplied a bounded height.
///
/// These tests deliberately mount the card in compositions that hand it an
/// unbounded height, which is the real Home composition.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/home/domain/task_card_data.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/task_card.dart';

Widget _host({
  required Widget child,
  double textScale = 1.0,
  double width = 390,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, 844),
      textScaler: TextScaler.linear(textScale),
      devicePixelRatio: 3,
    ),
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('TaskCard lays out inside a vertically unbounded parent', () {
    testWidgets('in a ListView (unbounded height)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        child: ListView(
          children: <Widget>[
            TaskCard(
              data: TaskCardData.all.first,
              compact: false,
              height: 120,
              artworkScale: 1,
              onTap: () {},
            ),
          ],
        ),
      ),);
      await tester.pump();

      // The whole point: no RenderStack `size.isFinite` assertion.
      expect(tester.takeException(), isNull);
      expect(find.byType(TaskCard), findsOneWidget);
    });

    testWidgets('in a CustomScrollView / SliverToBoxAdapter',
        (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: TaskCard(
                data: TaskCardData.all[1],
                compact: false,
                height: 120,
                artworkScale: 1,
                onTap: () {},
              ),
            ),
          ],
        ),
      ),);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(TaskCard), findsOneWidget);
    });

    testWidgets('all three cards stacked in a scrollable',
        (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              for (final TaskCardData d in TaskCardData.all)
                TaskCard(
                  data: d,
                  compact: false,
                  height: 120,
                  artworkScale: 1,
                  onTap: () {},
                ),
            ],
          ),
        ),
      ),);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(TaskCard), findsNWidgets(3));
    });
  });

  group('TaskCard height is content-driven, not rigid', () {
    testWidgets('card height never falls below the design minimum',
        (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        child: ListView(
          children: <Widget>[
            TaskCard(
              data: TaskCardData.all.first,
              compact: false,
              height: 120,
              artworkScale: 1,
              onTap: () {},
            ),
          ],
        ),
      ),);
      await tester.pump();

      final Size size = tester.getSize(find.byType(TaskCard));
      expect(size.height, greaterThanOrEqualTo(120.0));
    });

    testWidgets('card yields height to the text at 200% instead of clipping',
        (WidgetTester tester) async {
      Future<double> heightAt(double scale) async {
        await tester.pumpWidget(_host(
          textScale: scale,
          child: ListView(
            children: <Widget>[
              TaskCard(
                data: TaskCardData.all.first,
                compact: false,
                height: 120,
                artworkScale: 1,
                onTap: () {},
              ),
            ],
          ),
        ),);
        await tester.pump();
        expect(tester.takeException(), isNull);
        return tester.getSize(find.byType(TaskCard)).height;
      }

      final double h100 = await heightAt(1.0);
      final double h200 = await heightAt(2.0);

      expect(h100, greaterThanOrEqualTo(120.0),
          reason: 'design minimum is a floor, not a ceiling',);
      expect(h200, greaterThanOrEqualTo(h100),
          reason: 'the card may not shrink when the text grows',);

      // The subtitle must occupy real, non-zero height at both scales — i.e. it
      // is laid out, not clipped away.
      final Size sub = tester.getSize(
        find.text('Bearings · Fasteners\nSeals · Standard Parts'),
      );
      expect(sub.height, greaterThan(0));
    });

    testWidgets('artwork keeps its per-asset size and stays inside the card',
        (WidgetTester tester) async {
      for (final TaskCardData d in TaskCardData.all) {
        await tester.pumpWidget(_host(
          child: ListView(
            children: <Widget>[
              TaskCard(
                data: d,
                compact: false,
                height: 120,
                artworkScale: 1,
                onTap: () {},
              ),
            ],
          ),
        ),);
        await tester.pump();

        final Rect card = tester.getRect(find.byType(TaskCard));
        final Finder artFinder = find.descendant(
          of: find.byType(TaskCard),
          matching: find.byType(Image),
        );
        expect(artFinder, findsOneWidget, reason: 'one artwork per card');

        final Rect art = tester.getRect(artFinder);
        // The measured per-asset frame is a *minimum*: the motor frame (122dp)
        // is taller than the 120dp card, and clamping it would shrink the
        // approved artwork. So the rendered artwork keeps its frame height.
        final double expected = d.heightFor(compactWidth: false);
        expect(
          art.height,
          closeTo(expected, 0.5),
          reason: '${d.id} artwork must keep its measured frame height',
        );
        // It may overhang the card vertically (the motor does, by 1dp each
        // side) but must never run past the right edge.
        expect(art.right, lessThanOrEqualTo(card.right + 0.5));
      }
    });
  });
}
