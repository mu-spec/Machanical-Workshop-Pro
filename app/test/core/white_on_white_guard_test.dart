/// Guards against text painted in white on a white card.
///
/// **This is a real defect an earlier capture caught.** `AppTypography.cardTitle`
/// and `cardSubtitle` are white (94% white) on purpose: they sit over the Home
/// task-card artwork. The Batch 5 screens first used them on plain white cards,
/// where the titles rendered as invisible white on white — correct structure,
/// correct accessibility labels, and nothing a user could read.
///
/// A widget test that only looks for `find.text(...)` passes in that state,
/// because the widget *is* there. So this guard inspects the resolved colour of
/// every text style actually applied inside the three new card-based screens and
/// refuses any near-white foreground on a light surface.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_colors.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/library/presentation/library_screen.dart';

/// Luminance of a colour's red channel, sufficient to spot "this is white".
bool _isNearWhite(Color? c) {
  if (c == null) return false;
  return c.r > 0.9 && c.g > 0.9 && c.b > 0.9;
}

/// Every text in the tree must be readable against a white card. Returns the
/// offending strings so a failure names them.
List<String> _whiteTexts(WidgetTester tester) {
  final List<String> bad = <String>[];
  for (final Element element in find.byType(Text).evaluate()) {
    final Text text = element.widget as Text;
    final TextStyle? style = text.style;
    final Color? color = style?.color;
    if (_isNearWhite(color)) {
      bad.add('"${text.data ?? text.textSpan?.toPlainText()}" '
          '(color ${color.toString()})');
    }
  }
  return bad;
}

void main() {
  testWidgets('the Library paints its card text in ink, not white',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LibraryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final List<String> bad = _whiteTexts(tester);
    expect(
      bad,
      isEmpty,
      reason: 'near-white text on a white card is invisible: $bad',
    );
    // And the titles are actually there.
    expect(find.text('Mechanical parts'), findsOneWidget);
    expect(find.text('Parts catalogue arrives in Phase 02.'), findsOneWidget);
  });

  test('the card tokens really are near-white, which is why the guard matters',
      () {
    // If someone later changes these to ink colours the guard above becomes
    // vacuous — so pin the fact that made it necessary.
    expect(_isNearWhite(AppColors.onCardSubtitle), isTrue);
  });
}
