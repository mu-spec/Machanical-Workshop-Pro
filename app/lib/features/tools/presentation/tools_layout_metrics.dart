/// Derived layout metrics for the Tools dashboard.
///
/// The dashboard is authored at the same 390dp reference width as Home and uses
/// the same gutter tokens, so the two screens share one column. Three things are
/// derived from the *actual* width rather than hard-coded, because each one has
/// a failure mode the owner has already rejected once:
///
///  * **columns** — two at every supported width. Going to one column on a
///    tablet would be a different design, and the owner asked for two columns
///    explicitly.
///  * **artwork size** — shrinks as text scale grows so the descriptor keeps its
///    room, floored at 0.72 so the mechanical detail never degrades into mush
///    (identical policy and floor to [HomeLayoutMetrics]).
///  * **tile height** — a *minimum*. At 200% text the tile grows taller instead
///    of clipping. Forcing content into one viewport at 200% would mean
///    unreadable text, which the owner ruled out.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../core/constants/app_breakpoints.dart';
import '../../../core/theme/app_spacing.dart';

@immutable
class ToolsLayoutMetrics {
  const ToolsLayoutMetrics({
    required this.width,
    required this.textScale,
    required this.compact,
    required this.gutter,
    required this.contentWidth,
    required this.tileWidth,
    required this.artworkSize,
    required this.minTileHeight,
  });

  factory ToolsLayoutMetrics.resolve(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);

    // Same cap as Home: a 390dp composition must not stretch across 1000dp.
    final double contentWidth =
        size.width.clamp(0.0, AppSizes.contentMaxWidth).toDouble();

    final bool compact = contentWidth <= AppBreakpoints.compactWidth;
    final double gutter = compact ? AppSpacing.gutterCompact : AppSpacing.gutter;

    // One column gap, one page gutter on each side.
    final double tileWidth =
        (contentWidth - gutter * 2 - AppSpacing.toolTileGap) / 2;

    // Artwork shrinks as text grows; 0.72 floor, same as Home.
    final double artScale = (1.0 / textScale).clamp(0.72, 1.0);

    // The approved artwork size at the reference width, scaled for a compact
    // width and then for text. Floored at 56dp so a tile never becomes an icon.
    final double baseArt = compact
        ? AppSizes.toolArtworkCompact
        : AppSizes.toolArtwork;
    final double artworkSize = math.max(56, baseArt * artScale);

    // Minimum tile height. The descriptor is allowed two lines at normal scale
    // and more when text grows, so the extra line height is added rather than
    // squeezed in.
    final double baseHeight = compact
        ? AppSizes.toolTileHeightCompact
        : AppSizes.toolTileHeight;
    final double grown = baseHeight +
        (textScale > 1.0 ? (textScale - 1.0) * AppSizes.toolTileGrowPerScale : 0);

    return ToolsLayoutMetrics(
      width: size.width,
      textScale: textScale,
      compact: compact,
      gutter: gutter,
      contentWidth: contentWidth,
      tileWidth: tileWidth,
      artworkSize: artworkSize,
      minTileHeight: grown,
    );
  }

  final double width;
  final double textScale;
  final bool compact;
  final double gutter;
  final double contentWidth;
  final double tileWidth;
  final double artworkSize;
  final double minTileHeight;
}

/// Measures the height a row's titles need, and returns ONE height for both.
///
/// ## Why this exists
///
/// A row's two names do not always wrap to the same number of lines. At 390dp
/// "Materials Library" needs two lines while "3D Viewer" fits on one, so a
/// descriptor placed straight after its own title begins a full line lower on
/// one side of the row - 14 x 1.22 = 17.08dp, which is precisely what the owner
/// measured on device.
///
/// Aligning the column to the top does not help: that puts both title *tops* on
/// a line, but the descriptor hangs off the bottom of its own title. The fix has
/// to make the gap between title-top and descriptor-top identical across the
/// row, which means giving the title a region of agreed height.
///
/// ## Why it measures instead of estimating
///
/// Estimating from character counts assumes Manrope metrics. In the widget test
/// environment Flutter substitutes a fixed-advance test font, so every glyph is
/// much wider and most titles wrap to two lines. A character-count estimate
/// would therefore disagree with reality in both directions. [TextPainter] runs
/// the real layout with the real style, so the number is right in the app and in
/// the test, whatever font is in play.
///
/// Called once per row - three times for the grid - on data that does not
/// change, so it is never on the scroll path.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../core/theme/app_typography.dart';

/// The laid-out height of one line of the tile title style, at [textScale].
///
/// Derived from a real [TextPainter] rather than read from the style, because
/// `TextStyle.height` is a multiplier and the resolved line box also depends on
/// the font's ascent and descent.
double titleLineHeight({
  required bool compact,
  required double textScale,
}) {
  final TextStyle style = compact
      ? AppTypography.toolTileTitleCompact
      : AppTypography.toolTileTitle;
  final TextPainter painter = TextPainter(
    text: TextSpan(text: 'Ag', style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(textScale),
  )..layout();
  final double height = painter.height;
  painter.dispose();
  return height;
}

/// The plan for one row of tiles: the shared title region height, and whether
/// anything in the row needs more than one title line.
@immutable
class RowTitlePlan {
  const RowTitlePlan({required this.regionHeight, required this.maxLines});

  final double regionHeight;
  final int maxLines;
}

/// Resolves the shared title region for [names] laid out in [textWidth].
///
/// Both tiles in the row are given `regionHeight`, so their descriptors start at
/// the same offset even when one title wraps and the other does not. The region
/// is a whole number of title lines, so a partially painted line is never
/// clipped.
RowTitlePlan resolveRowTitlePlan({
  required List<String> names,
  required bool compact,
  required double textScale,
  required double textWidth,
}) {
  final TextStyle style = compact
      ? AppTypography.toolTileTitleCompact
      : AppTypography.toolTileTitle;
  final double lineHeight = titleLineHeight(
    compact: compact,
    textScale: textScale,
  );

  int maxLines = 1;
  for (final String name in names) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(textScale),
    )..layout(maxWidth: math.max(1, textWidth));
    final int lines = painter.computeLineMetrics().length;
    painter.dispose();
    if (lines > maxLines) maxLines = lines;
  }

  return RowTitlePlan(
    regionHeight: lineHeight * maxLines,
    maxLines: maxLines,
  );
}
