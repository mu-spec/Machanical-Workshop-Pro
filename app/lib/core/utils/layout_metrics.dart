/// Derived layout metrics for the Home screen.
///
/// The design is authored at a 390dp reference width. Rather than hard-coding
/// pixel positions, we derive everything from the *actual* width resolved at
/// runtime, so 320/360/390/412dp and tablet widths all compose correctly.
///
/// Two knobs exist, and they do different things:
///
///  * [compact] — set by width only. It drives typography and artwork scale.
///    At 320dp the card title drops 25→21 and the artwork scales down, which is
///    what the approved 320dp still shows.
///  * [textScale] — never shrinks anything. Above 1.0 the card grows taller and
///    the artwork yields horizontal space, so text is never clipped. Forcing
///    content into one viewport at 200% would mean unreadable text, which the
///    owner explicitly ruled out.
library;

import 'package:flutter/widgets.dart';

import '../constants/app_breakpoints.dart';
import '../theme/app_spacing.dart';

@immutable
class HomeLayoutMetrics {
  const HomeLayoutMetrics({
    required this.width,
    required this.textScale,
    required this.compact,
    required this.gutter,
    required this.contentWidth,
    required this.cardHeight,
    required this.artworkScale,
  });

  factory HomeLayoutMetrics.resolve(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);

    // On a wide screen the column is centred at contentMaxWidth; the design
    // should not stretch a 390dp composition across 1000dp.
    final double contentWidth =
        size.width.clamp(0.0, AppSizes.contentMaxWidth).toDouble();

    final bool compact = contentWidth <= AppBreakpoints.compactWidth;
    final double gutter = compact ? AppSpacing.gutterCompact : AppSpacing.gutter;

    // Artwork shrinks as text grows so the text keeps its room. Floor at 0.72
    // so the mechanical detail never degrades into mush.
    final double artScale = (1.0 / textScale).clamp(0.72, 1.0);

    final double baseCardHeight =
        compact ? AppSizes.cardHeightCompact : AppSizes.cardHeight;

    // Card height is a *minimum*. Above 1.0 scale we add the extra line height
    // the subtitle needs rather than letting it overflow.
    final double grownCardHeight = baseCardHeight +
        (textScale > 1.0 ? (textScale - 1.0) * 34.0 : 0.0);

    return HomeLayoutMetrics(
      width: size.width,
      textScale: textScale,
      compact: compact,
      gutter: gutter,
      contentWidth: contentWidth,
      cardHeight: grownCardHeight,
      artworkScale: artScale,
    );
  }

  final double width;
  final double textScale;
  final bool compact;
  final double gutter;
  final double contentWidth;
  final double cardHeight;
  final double artworkScale;
}
