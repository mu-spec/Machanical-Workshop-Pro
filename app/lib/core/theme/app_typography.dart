/// Typography tokens. Manrope, bundled locally — never fetched.
///
/// Sizes are *logical pixels at 1.0 text scale* matching the approved still.
/// Accessibility scaling is applied on top by Flutter's own
/// `MediaQuery.textScaler`, and the layout is built to grow rather than clip.
///
/// The compact-width variants are deliberately not smaller than 12.5 for any
/// body text: the owner caught the preview shipping a 10.7px compact subtitle,
/// so 12.5 is the documented floor for card subtitles at every width.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTypography {
  static const String fontFamily = 'Manrope';

  /// Absolute floor for any readable body copy in this app.
  static const double bodyFloor = 12.5;

  static const TextStyle wordmark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18.5,
    fontWeight: FontWeight.w800,
    height: 1.06,
    letterSpacing: -0.6, // ≈ -0.032em
    color: AppColors.navy900,
  );

  static const TextStyle wordmarkCompact = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16.5,
    fontWeight: FontWeight.w800,
    height: 1.08,
    letterSpacing: -0.5,
    color: AppColors.navy900,
  );

  static const TextStyle tagline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.13,
    color: AppColors.ink500,
  );

  static const TextStyle searchHint = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.05,
    color: AppColors.ink400,
  );

  static const TextStyle searchValue = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.05,
    color: AppColors.navy900,
  );

  /// White title reserved for the blue Home artwork cards.
  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 25,
    fontWeight: FontWeight.w800,
    height: 1.02,
    letterSpacing: -0.82, // ≈ -0.033em
    color: AppColors.white,
  );

  static const TextStyle cardTitleCompact = TextStyle(
    fontFamily: fontFamily,
    fontSize: 21,
    fontWeight: FontWeight.w800,
    height: 1.04,
    letterSpacing: -0.62,
    color: AppColors.white,
  );

  static const TextStyle cardSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 1.44,
    letterSpacing: 0.05,
    color: AppColors.onCardSubtitle,
  );

  /// Card typography for white and pale surfaces. The artwork styles above
  /// remain white for Home and other deliberately dark surfaces.
  static const TextStyle lightCardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    height: 1.25,
    color: AppColors.navy900,
  );

  static const TextStyle lightCardTitleCompact = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w800,
    height: 1.25,
    color: AppColors.navy900,
  );

  static const TextStyle lightCardSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 1.44,
    color: AppColors.ink600,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.41, // ≈ -0.024em
    color: AppColors.navy900,
  );

  static const TextStyle sectionAction = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.07,
    color: AppColors.blue600,
  );

  static const TextStyle projectTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.24,
    color: AppColors.navy900,
  );

  static const TextStyle projectMeta = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    color: AppColors.ink500,
  );

  static const TextStyle emptyTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.34,
    color: AppColors.navy900,
  );

  static const TextStyle emptyBody = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 1.55,
    color: AppColors.ink500,
  );

  static const TextStyle actionLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.16,
    color: AppColors.white,
  );

  static const TextStyle navLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1,
    letterSpacing: -0.14,
    color: AppColors.navInactive,
  );

  static const TextStyle navLabelActive = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w800,
    height: 1,
    letterSpacing: -0.14,
    color: AppColors.white,
  );

  static const TextStyle stubTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    color: AppColors.navy900,
  );

  static const TextStyle stubBody = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.6,
    color: AppColors.ink600,
  );

  // ── Tools dashboard (Batch 2) ──────────────────────────────────────────────
  //
  // Every size here is at or above the 12.5 body floor. The descriptor in
  // particular is *not* a caption: at 320dp two columns the tile is 138dp wide,
  // so a 12.5/600 descriptor is the smallest that stays legible when it wraps to
  // two lines. The owner rejected a 10.7px compact subtitle in Phase 00, and
  // this is the same class of mistake.

  /// Module name on a Tools tile.
  static const TextStyle toolTileTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w800,
    height: 1.22,
    letterSpacing: -0.26,
    color: AppColors.navy900,
  );

  /// Compact-width module name. Two points down, never more: "Fabrication Tools"
  /// and "Cutting Optimizer" are the longest names and both still wrap cleanly
  /// to two lines at 320dp.
  static const TextStyle toolTileTitleCompact = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w800,
    height: 1.24,
    letterSpacing: -0.2,
    color: AppColors.navy900,
  );

  /// Descriptor under the module name. Held at the body floor on purpose.
  static const TextStyle toolTileDescriptor = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 1.34,
    letterSpacing: 0,
    color: AppColors.ink500,
  );

  /// Small all-caps eyebrow, used for the phase label on a module screen.
  static const TextStyle eyebrow = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: 0.72,
    color: AppColors.blue600,
  );

  /// "Planned capabilities" heading on a module screen.
  static const TextStyle capabilityHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w800,
    height: 1.25,
    letterSpacing: -0.1,
    color: AppColors.navy900,
  );

  /// One planned capability line. Comfortably above the floor because these are
  /// read, not scanned.
  static const TextStyle capabilityItem = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.5,
    color: AppColors.ink700,
  );

  /// The availability statement — the most important paragraph on a module
  /// screen, so it gets body weight rather than caption weight.
  static const TextStyle availabilityBody = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.6,
    color: AppColors.ink600,
  );

  /// Dashboard section heading, e.g. "Six tools". Matches [sectionTitle].
  // ── Batch 3: Projects ─────────────────────────────────────────────────────
  //
  // Additions only. Sizes come from the reference app bar, Design_System input
  // rules and the C008 StatusChip spec, as listed in
  // projects-design.html section 11.

  /// App-bar title on a pushed screen ("Projects", a project name).
  static const TextStyle pageTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 21.5,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    color: AppColors.navy900,
  );

  /// Subtitle under the app-bar title ("Manage your workshop jobs").
  static const TextStyle pageSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.05,
    color: AppColors.ink500,
  );

  /// Text inside a filled text field.
  static const TextStyle fieldValue = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: AppColors.navy900,
  );

  /// Label above or inside a text field.
  static const TextStyle fieldLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.1,
    color: AppColors.ink600,
  );

  /// Inline validation message under a field. Small but never below the
  /// readable floor, and paired with an icon and a live region so colour is not
  /// the only signal.
  static const TextStyle fieldError = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    height: 1.35,
    color: AppColors.danger,
  );

  /// Text and icons on a pale caution surface use the matching semantic ink.
  static const TextStyle warningBody = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    height: 1.44,
    color: AppColors.statusWarningFg,
  );

  /// StatusChip label (C008).
  static const TextStyle statusChip = TextStyle(
    fontFamily: fontFamily,
    fontSize: 10.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.1,
  );

  /// Segmented-control segment label (C007).
  static const TextStyle segment = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
  );

  /// Detail-row label on the project detail card ("Name", "Created").
  static const TextStyle detailLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.05,
    color: AppColors.ink500,
  );

  /// Detail-row value.
  static const TextStyle detailValue = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.15,
    color: AppColors.navy900,
  );

  /// Section heading inside a card ("Project record").
  static const TextStyle cardHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.1,
    color: AppColors.navy900,
  );

  // ── Batch 4: onboarding ───────────────────────────────────────────────────
  //
  // The welcome headline is the largest type in the app and the only two-line
  // display style. Scaled from the reference (which shows ~30sp at 390dp) but
  // clamped by the same 200% ceiling as the rest of the app, and allowed to wrap
  // rather than ellipsise: it is a fixed approved sentence, and cutting it in
  // half at 320dp reads as a bug.

  /// "Your workshop, in your pocket." — the welcome headline.
  static const TextStyle welcomeHeadline = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 30,
    height: 1.12,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.9,
    color: AppColors.navy900,
  );

  /// "One place to identify, design, fabricate and maintain."
  static const TextStyle welcomeSubhead = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 14.5,
    height: 1.4,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
    color: AppColors.ink500,
  );

  /// A benefit row's title. Same weight as [cardHeading] but a point larger,
  /// matching the reference's three benefit lines.
  static const TextStyle benefitTitle = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 15,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: AppColors.navy900,
  );

  static const TextStyle benefitBody = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 12.5,
    height: 1.3,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.05,
    color: AppColors.ink500,
  );

  /// The "MECHANICAL WORKSPACE" overlay on the hero card. Tracked caps, white.
  static const TextStyle heroOverlayLabel = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.05,
    color: AppColors.white,
  );

  /// The footer reassurance line: "No account required - Offline-first".
  static const TextStyle welcomeFootnote = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 12.5,
    height: 1.3,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.05,
    color: AppColors.ink500,
  );

  /// The measurement option card's title and subtitle.
  static const TextStyle optionTitle = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.25,
    color: AppColors.navy900,
  );

  static const TextStyle optionBody = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.05,
    color: AppColors.ink500,
  );

  /// The `mm` / `kg` / `N` chips inside an option card.
  static const TextStyle unitChip = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 12.5,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
    color: AppColors.ink600,
  );

  /// The tracked-caps section label: "DEFAULT MEASUREMENT SYSTEM".
  static const TextStyle fieldSectionLabel = TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: 11.5,
    height: 1.2,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.85,
    color: AppColors.ink500,
  );

  static const TextStyle toolsSectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.41,
    color: AppColors.navy900,
  );
}
