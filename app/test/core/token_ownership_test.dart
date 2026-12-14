/// Guards the *ownership* of theme tokens, not just their values.
///
/// ## Why this file exists
///
/// Two consecutive releases failed owner-side verification with the same defect:
/// a constant was declared on `AppSizes` while every call site asked
/// `AppSpacing` for it.
///
///   1. `toolTileGap` — 3 compile errors.
///   2. `toolTilePadV`, `toolTileArtGap`, `toolTileNameGap` — 7 compile errors.
///
/// The second happened *after* a fix, because the replacement static audit never
/// actually implemented the class-member resolution it claimed to. A standalone
/// Python checker also depends on somebody remembering to run it.
///
/// This test closes that hole from inside the suite the owner already runs. If a
/// token migrates to the wrong class, the reference below stops resolving and
/// `flutter test` fails at compile time of this file — before anything else can
/// pass and hide it.
///
/// **The rule being enforced:**
///   * `AppSpacing` owns layout GAPS and PADDING (gutter, cardGap, toolTileGap,
///     toolTilePadV, toolTileArtGap, toolTileNameGap, the xxs..xxl ramp)
///   * `AppSizes` owns element DIMENSIONS (heights, widths, artwork frames)
///   * `AppRadius` owns corner radii
///
/// A token that genuinely needs to move is a deliberate decision: move it, update
/// this file, and the diff shows the reasoning.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';

void main() {
  group('Tools tokens are owned by the class that their call sites name', () {
    test('the tile interior rhythm lives on AppSpacing', () {
      // These four are referenced as `AppSpacing.x` by tool_tile.dart and by
      // tools_screen_test.dart. Reading them here fails to COMPILE if any one
      // is moved off AppSpacing, which is the failure we want: loud and early.
      expect(AppSpacing.toolTileGap, 10, reason: 'grid gap, approved 10dp');
      expect(AppSpacing.toolTilePadV, 10, reason: 'tile vertical padding');
      expect(AppSpacing.toolTileArtGap, 6, reason: 'artwork to name');
      expect(AppSpacing.toolTileNameGap, 2, reason: 'name to descriptor');
    });

    test('element dimensions stay on AppSizes and are NOT gaps', () {
      expect(
        AppSizes.toolArtwork,
        80,
        reason: 'the frame each tile artwork is fitted into',
      );
      expect(AppSizes.toolArtworkCompact, 68);
      expect(AppSizes.toolArtworkMaxScale, 1.10);
      expect(AppSizes.toolTileHeight, 158);
      expect(AppSizes.toolTileHeightCompact, 146);
    });

    test('the compaction floor sits below the natural card height', () {
      // The refinement is only visible if the minimum height does not bind.
      // A two-line card at 390dp is 166.6dp naturally:
      //   20 padding + 88 slot + 6 + 17.08 name + 2 + 33.5 descriptor
      expect(
        AppSizes.toolTileHeight,
        lessThan(166.6),
        reason: 'a floor at or above the natural height cancels the approved '
            'compaction silently, while every spacing token still reads correct',
      );
    });

    test('the optical multipliers are unchanged by layout work', () {
      // Compaction moves frames, never the measured optical balance between the
      // six illustrations. These are the approved, measured values.
      expect(
        AppSizes.toolArtworkMaxScale,
        1.10,
        reason: '3D Viewer at 1.097 is the tallest; the slot reserves this',
      );
      expect(
        AppSizes.toolArtwork,
        greaterThan(60),
        reason: 'a frame this small would make a 256px render look soft',
      );
    });

    test('gaps stay on AppSpacing and radii on AppRadius', () {
      expect(AppSpacing.gutter, 18);
      expect(AppSpacing.gutterCompact, 14);
      expect(AppSpacing.cardGap, 10);
      expect(AppSpacing.minTouchTarget, 48);
      expect(AppRadius.card, 18);
      expect(AppRadius.action, 13);
    });
  });
}
