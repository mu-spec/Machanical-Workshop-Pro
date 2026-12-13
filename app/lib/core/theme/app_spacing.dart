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

  /// The box each Tools tile artwork is fitted into at the 390dp reference
  /// width. This is a *frame*, and every file is a square with the subject
  /// inside it, so one shared frame plus a per-tile optical multiplier in
  /// [ToolModule.artworkScale] gives equal apparent weight. Using a shared frame
  /// *without* the multiplier is what makes one subject read heavier than its
  /// neighbours.
  static const double toolArtwork = 92;

  /// Largest optical multiplier in [ToolModule.all] (3D Viewer, 1.097). The row
  /// reserves `toolArtwork * this`, so the tallest artwork fits without the two
  /// columns disagreeing about height.
  static const double toolArtworkMaxScale = 1.10;

  /// Compact-width artwork frame (320dp).
  static const double toolArtworkCompact = 78;

  /// Minimum tile height at the reference width. A minimum, not a fixed value:
  /// the tile grows instead of clipping when text scales up.
  static const double toolTileHeight = 172;
  static const double toolTileHeightCompact = 160;

  /// Extra height added per 1.0 of text scale, so a two-line descriptor at 200%
  /// keeps its full line height.
  static const double toolTileGrowPerScale = 46;

  /// Width of the hairline rule above the "Planned capabilities" block on a
  /// module screen.
  static const double moduleRuleWidth = 44;
}
