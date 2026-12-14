/// Spacing, radius and size tokens.
///
/// The design is built on a 4-ish logical-pixel rhythm but uses a handful of
/// optically-tuned values (10.5, 18, 22) taken from the approved still. Those
/// are named rather than rounded away, so the build matches the artwork.
library;

abstract final class AppSpacing {
  /// Horizontal page gutter: 18dp at the reference 390dp width, 14dp when
  /// the layout is compact (<= 340dp wide).
  static const double gutter = 18;
  static const double gutterCompact = 14;

  /// Gap between the three task cards.
  static const double cardGap = 10;

  /// Both gaps in the two-column Tools grid: the column gap between the two
  /// tiles of a row, and the row gap between rows. Approved at 10dp, and equal
  /// to [cardGap] so the two dashboards share one vertical rhythm rather than
  /// almost agreeing.
  static const double toolTileGap = 10;

  // ── Tools tile interior rhythm (Batch 2 refinement) ──────────────────────
  //
  // These three live here, with the other LAYOUT gaps, and not in AppSizes.
  // AppSizes holds element *dimensions* (heights, widths, frames); a padding
  // and two inter-element gaps are spacing. Keeping them next to toolTileGap
  // means the whole Tile rhythm is readable in one place, and means a caller
  // reaching for `AppSpacing.<gap>` is correct by construction.

  /// Padding above the artwork and below the descriptor. Was 12. 10dp is still
  /// clear of the 18dp card radius, so nothing crowds the corner curve.
  static const double toolTilePadV = 10;

  /// Gap between the artwork slot and the module name. Was 8.
  static const double toolTileArtGap = 6;

  /// Gap between the module name and its descriptor. Was 3. The two lines are
  /// one block, so this stays small enough to read as a unit.
  static const double toolTileNameGap = 2;

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 6;
  static const double smm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;

  /// Minimum interactive target required by the owner (R1).
  static const double minTouchTarget = 48;

  // ── Batch 4 ───────────────────────────────────────────────────────────────

  /// The measurement illustration card's minimum height, before text scales.
  static const double unitIllustrationHeight = 132;

  /// Settings row icon tile. The reference's rounded square; large enough to
  /// read as an object, small enough not to dominate a 15sp row title.
  static const double settingsIconTile = 40;
  static const double settingsIconTileRadius = 11;

  /// Onboarding primary action height. Not below the 48dp target floor.
  static const double onboardingActionHeight = 52;

  /// The hero card on the welcome screen, as a fraction of available width.
  /// A ratio rather than a fixed height, so the composition keeps its
  /// proportions at 320dp and at 412dp instead of cropping.
  static const double welcomeHeroAspect = 0.62;

  /// Measurement option card internals.
  static const double optionCardRadius = 14;
  static const double optionChipRadius = 7;
  static const double optionChipPadH = 9;
  static const double optionChipPadV = 3;

}

abstract final class AppRadius {
  static const double card = 18;
  static const double emptyState = 18;
  static const double navChip = 16;
  static const double search = 14;
  static const double thumbWell = 10;
  static const double action = 13;
  static const double pill = 999;
}

abstract final class AppSizes {
  /// Card height at the reference width. This is a *minimum* in the
  /// implementation: at large text scales the card grows instead of clipping.
  static const double cardHeight = 120;

  // ── Batch 4: settings and onboarding ──────────────────────────────────────

  /// Settings header: tall enough for the 48dp back target plus its padding, and
  /// for the ghost decoration to be clipped to the header's own bounds.
  static const double settingsHeaderHeight = 72;

  /// The column reserved on the right of the Settings header for the ghosted
  /// gear, so the title cannot run underneath it.
  static const double settingsGhostReserve = 56;

  static const double cardHeightCompact = 104;

  /// Artwork **frame** heights (the box the 600x600 source is fitted into), not
  /// subject heights.
  ///
  /// These are derived from measured alpha bounds, not guessed. The visible
  /// subject occupies a different fraction of each 600x600 frame — 88.0% for the
  /// bearing, 75.8% for the reducer, 77.0% for the motor — so a single shared
  /// frame size reproduces the exact Phase 00 defect where the motor read small.
  ///
  /// With these values the *subjects* land at 96.0 / 90.4 / 94.2dp, preserving
  /// the ratios approved in v2 (114.0 : 107.4 : 111.9). The reducer is
  /// deliberately ~6% smaller than the bearing, matching the approved design.
  static const double artworkFrameBearing = 109;
  static const double artworkFrameReducer = 119;
  static const double artworkFrameMotor = 122;

  /// Compact-width frame heights (card is 104dp tall at 320dp wide).
  static const double artworkFrameBearingCompact = 92;
  static const double artworkFrameReducerCompact = 100;
  static const double artworkFrameMotorCompact = 103;

  /// Right-hand offsets, per asset, so no subject touches the card edge.
  static const double artworkOffsetBearing = 6;
  static const double artworkOffsetReducer = 4;
  static const double artworkOffsetMotor = 2;

  static const double logo = 40;
  static const double logoCompact = 34;
  static const double navBarHeight = 66;
  static const double navChipHeight = 50;
  static const double navIcon = 23;
  static const double headerIcon = 22;
  static const double headerButton = 48; // 48dp target, 22dp glyph
  /// Search field height (the approved visual). 48dp at normal widths and
  /// 48dp when compact: requirement R1 is a minimum, so the reference's 46dp
  /// compact override cannot be used. Compact now differs only in its gutter.
  static const double searchHeight = 48;
  static const double searchHeightCompact = 48;

  /// Hard floor for the search field at every supported width. Used as a
  /// MINIMUM in the layout so a future compact variant cannot take the field
  /// under the 48dp requirement by accident.
  static const double searchMinTouchTarget = 48;

  /// Search field corner radius. The approved design is a full pill, not a
  /// rounded rectangle; 999 clamps to a stadium at any height.
  static const double searchRadius = 999;
  static const double thumbWell = 42;
  static const double folderChip = 40;
  static const double actionHeight = 48; // 48dp target (R1)
  static const double dividerIndent = 60;

  /// Content max width on tablets and desktop. Beyond this the Home column is
  /// centred rather than stretched, which is what keeps the card proportions
  /// correct on larger screens.
  static const double contentMaxWidth = 600;

  // ── Tools dashboard (Batch 2) ────────────────────────────────────────────
  //
  // Vertical rhythm inside a tile (Batch 2 refinement).
  //
  // The card is dominated by its artwork slot, which is 54% of the reference
  // height, so trimming gaps alone cannot deliver the approved 10-15% and still
  // leaves the cards looking airy. The refinement pairs a small padding/gap
  // reduction with a *uniform* reduction of the artwork frame, which keeps the
  // six tiles in the same optical relationship to each other because every one
  // moves by the same factor. Nothing is resampled: the frame shrinks by 13%,
  // the 256px sources then render at 0.29 native scale instead of 0.33, and
  // `FilterQuality.high` has *more* headroom than before, not less.

  /// The box each Tools tile artwork is fitted into at the 390dp reference
  /// width. This is a *frame*, and every file is a square with the subject
  /// inside it, so one shared frame plus a per-tile optical multiplier in
  /// [ToolModule.artworkScale] gives equal apparent weight. Using a shared frame
  /// *without* the multiplier is what makes one subject read heavier than its
  /// neighbours.
  ///
  /// Refined from 92 to 80 so the cards are 10.8% more compact. The artwork
  /// *files* and every optical multiplier are unchanged, so the visual balance
  /// between the six illustrations is preserved exactly.
  static const double toolArtwork = 80;

  /// Largest optical multiplier in [ToolModule.all] (3D Viewer, 1.097). The row
  /// reserves `toolArtwork * this`, so the tallest artwork fits without the two
  /// columns disagreeing about height.
  static const double toolArtworkMaxScale = 1.10;

  /// Card border width. [ToolTile] paints its outline with
  /// `Border.all(color: AppColors.border)`, whose default width is 1.0.
  ///
  /// This is a *size*, not a styling nicety, because `Container` folds a
  /// decoration's border into padding (widgets/container.dart:
  /// `padding.add(decoration.padding)`), so a bordered card is 2dp taller than
  /// its content and padding alone. It is named here because any height
  /// arithmetic that omits it is short by exactly that amount - which is what
  /// made the compaction test expect 200.41dp for a 203dp card.
  static const double toolTileBorderWidth = 1.0;

  /// Compact-width artwork frame (320dp). Refined from 78 to 68 in proportion
  /// with [toolArtwork], so the compact layout is the same design at a smaller
  /// width rather than a second design.
  static const double toolArtworkCompact = 68;

  /// Minimum tile height at the reference width. A minimum, not a fixed value:
  /// the tile grows instead of clipping when text scales up.
  ///
  /// Refined 172 -> 158 in step with the 10.8% spacing reduction. This matters
  /// more than it looks: the refined two-line card is naturally 166.6dp, so the
  /// old 172dp floor would have *bound* and the whole refinement would have been
  /// invisible on a device while every spacing token still read as changed. 158
  /// sits just under the natural height, so the tile is content-driven and this
  /// value only guarantees a sane minimum for a short one-line tile.
  static const double toolTileHeight = 158;
  static const double toolTileHeightCompact = 146;

  /// Extra height added per 1.0 of text scale, so a two-line descriptor at 200%
  /// keeps its full line height.
  static const double toolTileGrowPerScale = 46;

  /// Width of the hairline rule above the "Planned capabilities" block on a
  /// module screen.
  static const double moduleRuleWidth = 44;

  // ── Batch 3: Projects ─────────────────────────────────────────────────────
  // Dimensions measured off the reference screens at the 390dp authored width.

  /// Project row thumbnail well (C011).
  static const double projectThumb = 76;

  /// Height of the segmented control and of the status chip.
  static const double segmentHeight = 38;
  static const double statusChipHeight = 22;

  /// Overflow (kebab) tap target on a project row.
  static const double rowActionTarget = 48;

  /// Floating create button.
  static const double createFab = 56;

  /// Height of a project detail row.
  static const double detailRowHeight = 46;
}
