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
