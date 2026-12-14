/// One tile in the Tools dashboard.
///
/// Composition, back to front:
///   1. white card, 1dp border, 18dp radius — the same card language as the
///      approved Home empty state
///   2. artwork, fitted `contain` into a square frame and scaled by the tile's
///      measured optical multiplier
///   3. module name
///   4. descriptor
///
/// The whole card is one semantics node and one tap target, never smaller than
/// 48dp. It is a real `InkWell`, so it responds to a press rather than looking
/// like a control and doing nothing — there are no dead tiles here: every one
/// navigates to a screen that states honestly what does not exist yet.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tool_module.dart';

class ToolTile extends StatelessWidget {
  const ToolTile({
    required this.module,
    required this.compact,
    required this.artworkSize,
    required this.minHeight,
    required this.titleHeight,
    required this.onTap,
    super.key,
  });

  final ToolModule module;

  /// Drives the tighter name ramp at 320dp. Passed in rather than read from
  /// `MediaQuery` so the breakpoint lives in exactly one place
  /// ([ToolsLayoutMetrics]).
  final bool compact;

  /// Frame size the artwork is fitted into, already reduced for text scale.
  final double artworkSize;

  /// Minimum height. The card grows past this rather than clipping.
  final double minHeight;

  /// Height of the shared title region, resolved for the whole row by
  /// [ToolsLayoutMetrics.titleRegionFor]. Both tiles in a row receive the same
  /// value, which is what keeps their descriptors starting at one offset even
  /// when one title wraps to two lines and the other fits on one.
  final double titleHeight;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${module.name}. ${module.descriptor}',
      excludeSemantics: true,
      // The card is a Container, not a Material: a BoxShadow painted by an `Ink`
      // decoration is clipped away by the enclosing Material's rounded clip, so
      // the tile would render perfectly flat. The shadow and border live on the
      // Container; the Material inside is transparent and exists only to host the
      // ink splash, which the Container's own clip keeps inside the radius.
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x0A0A1930),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
            BoxShadow(
              color: Color(0x140A1930),
              blurRadius: 22,
              offset: Offset(0, 9),
              spreadRadius: -18,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  10,
                  AppSpacing.toolTilePadV,
                  10,
                  AppSpacing.toolTilePadV,
                ),
                // TOP-aligned, not centred. The row stretches both tiles to the
                // taller one, and the six descriptors do not all wrap to the
                // same number of lines: at 390dp "Flat patterns · transitions"
                // fits on one line while "Grades · density · strength" needs
                // two. Centring the block meant a two-line tile pushed its name
                // about 8dp higher than its one-line partner, so Materials
                // Library's title and descriptor sat visibly above 3D Viewer's
                // in the same row. Anchoring to the top gives every tile in a
                // row one title baseline and one descriptor baseline; the
                // leftover height falls below the copy, where there is nothing
                // to misalign.
                //
                // `heightFactor: 1` keeps this safe if the tile is ever mounted
                // with an unbounded height: it then shrinks to its content.
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 1,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: <Widget>[
                      _Artwork(module: module, size: artworkSize),
                      const SizedBox(height: AppSpacing.toolTileArtGap),
                      // ── Shared title region ────────────────────────────────
                      //
                      // The row's two titles do not always occupy the same
                      // number of lines, and that is what broke alignment.
                      // Measured on device at 390dp: "Materials Library"
                      // wrapped to two lines while "3D Viewer" fitted on one,
                      // so the descriptor that follows the title started a full
                      // title line — 14 x 1.22 = 17.08dp — lower on one side.
                      // The owner measured exactly 17dp.
                      //
                      // Top-aligning the column could not fix that: top
                      // alignment puts both TITLE tops on one line, but the
                      // descriptor hangs off the bottom of its own title.
                      //
                      // So the title is given its own region whose height is
                      // agreed across the row by [_TitleHeights], and both
                      // titles are pinned to that region's TOP. Descriptors then
                      // begin at an identical offset regardless of how the
                      // partner wrapped.
                      //
                      // Still no maxLines and no ellipsis. The region is sized
                      // to the TALLEST title in the row, so the shorter one is
                      // padded with space, never the longer one clipped. If the
                      // tallest title needs three lines at 200% text, the region
                      // grows and the row grows with it.
                      SizedBox(
                        height: titleHeight,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Text(
                            module.name,
                            style: compact
                                ? AppTypography.toolTileTitleCompact
                                : AppTypography.toolTileTitle,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.toolTileNameGap),
                      Text(
                        module.descriptor,
                        style: AppTypography.toolTileDescriptor,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.module, required this.size});

  final ToolModule module;
  final double size;

  @override
  Widget build(BuildContext context) {
    // The optical multiplier is applied to the FRAME, not to the image inside
    // it: a square frame of (size * scale) reproduces the approved alpha-mass
    // equalisation without ever resampling the file.
    final double frame = size * module.artworkScale;

    // The row reserves the tallest frame any tile needs, so a tile with a
    // multiplier above 1.0 cannot add a row of height and knock the two columns
    // out of alignment with each other.
    return SizedBox(
      height: size * AppSizes.toolArtworkMaxScale,
      child: Center(
        child: SizedBox(
          width: frame,
          height: frame,
          child: Image.asset(
            module.assetPath,
            fit: BoxFit.contain,
            // These are photographic cut-outs and the owner required sharpness
            // to be preserved. High-quality resampling, no upscaling of source.
            filterQuality: FilterQuality.high,
            excludeFromSemantics: true,
            errorBuilder: (
              BuildContext context,
              Object error,
              StackTrace? stack,
            ) {
              // A missing asset must never paint a broken box over the design.
              // Fail to an empty slot and report in debug only.
              assert(() {
                debugPrint(
                  'ToolTile artwork failed to load: ${module.assetPath} ($error)',
                );
                return true;
              }());
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }
}
