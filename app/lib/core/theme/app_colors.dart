/// Colour tokens for Mechanical Workshop Pro.
///
/// Single source of truth. Values are transcribed from the approved v2 Home
/// design (`docs/design/previews/home-screen-preview.html`) and the reference
/// crops — not invented. Widgets must never hard-code a colour that exists
/// here.
library;

import 'package:flutter/painting.dart';

abstract final class AppColors {
  // Brand blue ramp — card gradients, selected nav chip, empty-state action.
  static const Color blue900 = Color(0xFF00306B);
  static const Color blue800 = Color(0xFF013A78);
  static const Color blue700 = Color(0xFF024C91);
  static const Color blue600 = Color(0xFF0057B8); // primary brand / logo fill
  static const Color blue500 = Color(0xFF0667C3);

  /// Card gradient stops, top-left to bottom-right (135°).
  static const List<Color> cardGradient = <Color>[
    Color(0xFF0C79D6),
    Color(0xFF0A63BC),
    Color(0xFF064E9C),
    Color(0xFF023B7C),
    Color(0xFF012A5C),
  ];
  static const List<double> cardGradientStops = <double>[0, .22, .52, .78, 1];

  /// Selected bottom-navigation chip (180°).
  static const Color navActiveTop = Color(0xFF076DD1);
  static const Color navActiveBottom = Color(0xFF0359AF);

  /// Empty-state primary action (180°).
  static const Color actionTop = Color(0xFF0B6FCE);
  static const Color actionBottom = Color(0xFF04548F);

  // Neutrals.
  static const Color navy900 = Color(0xFF0A1930); // primary text
  static const Color navy800 = Color(0xFF12233D);
  static const Color ink700 = Color(0xFF25344D);
  static const Color ink600 = Color(0xFF41536B);
  static const Color ink500 = Color(0xFF55677F); // tagline, secondary text
  static const Color ink400 = Color(0xFF5A6B80); // search placeholder
  static const Color navInactive = Color(0xFF2A3A50);

  static const Color canvas = Color(0xFFEFF3F9); // cool off-white page
  static const Color white = Color(0xFFFFFFFF);
  static const Color surface50 = Color(0xFFF9FAFD); // nav bar base
  static const Color surface100 = Color(0xFFF4F8FD); // project thumbnail well
  static const Color border = Color(0xFFDCE4EE);
  static const Color borderStrong = Color(0xFFBFCAD8);

  /// Empty-state dashed decorative ring (24% blue).
  static const Color dashedRing = Color(0x3D0667C3);

  /// Empty-state folder chip fill (180°).
  static const Color folderChipTop = Color(0xFFEAF3FD);
  static const Color folderChipBottom = Color(0xFFDCEAFA);

  // Overlays that sit on the blue cards.
  static const Color onCardSubtitle = Color(0xF0FFFFFF); // 94% white
  static const Color cardHighlight = Color(0x33FFFFFF); // 20% white skim
  static const Color cardAnchor = Color(0x9E001630); // 62% navy anchor
  static const Color cardChamfer = Color(0x57FFFFFF); // 34% top chamfer
  static const Color blueprintLine = Color(0x22000000); // white lines, low alpha

  /// Shadow tint used under cards and the nav bar.
  static const Color shadowNavy = Color(0xBF02204A);

  // ── Batch 3: Projects ─────────────────────────────────────────────────────
  //
  // Additions only; nothing above changed. Values are taken from
  // docs/final-design/projects/projects-design.html section 11, which sourced
  // them from Master_Visual_Design.html (.chip, .chip.ready, .chip.draft,
  // .danger, .notice.err).
  //
  // The three chip palettes are the reference's own status colours. Batch 3
  // fills them from real timestamp data because the schema has no status
  // column; the colours and geometry are the approved ones, and when Phase 06
  // adds genuine status these palettes are already the right ones.

  /// Info chip - the reference's "In Progress" pill.
  static const Color statusInfoBg = Color(0xFFE4EEFC);
  static const Color statusInfoFg = Color(0xFF0B4F9E);

  /// Success chip - the reference's "Completed" pill.
  static const Color statusSuccessBg = Color(0xFFDDF3E4);
  static const Color statusSuccessFg = Color(0xFF1B7A45);

  /// Warning chip - the reference's "Draft" pill.
  static const Color statusWarningBg = Color(0xFFFBEEDF);
  static const Color statusWarningFg = Color(0xFF8A5320);

  /// Destructive action and its surfaces. The reference's own danger red, not a
  /// generic Material error colour.
  static const Color danger = Color(0xFFB42318);
  static const Color dangerBg = Color(0xFFFFF0EF);
  static const Color dangerLine = Color(0xFFEFC8C5);

  // ── Batch 4: Settings and onboarding ──────────────────────────────────────
  //
  // Values read from the approved references, not invented. Where the reference
  // and an existing token agree the existing token is used instead; these are
  // only the surfaces the references need and the app did not yet have.

  /// Settings row icon tile: the pale blue square behind a blue outline glyph.
  /// `13-settings.webp`, sampled from the Appearance and Units tiles.
  static const Color settingsTileBg = Color(0xFFE8F1FC);
  static const Color settingsTileIcon = Color(0xFF0B5FB0);

  /// The selected state of a measurement option card: pale blue fill with a
  /// brand-blue border, per `Welcome_Units_V2.png` screen 02.
  static const Color optionSelectedBg = Color(0xFFF2F7FE);
  static const Color optionSelectedBorder = Color(0xFF0057B8);

  /// Hairline around an unselected option card.
  static const Color optionBorder = Color(0xFFDCE4EE);

  /// The step indicator's filled and unfilled bars on the welcome flow.
  static const Color stepActive = Color(0xFF0057B8);
  static const Color stepInactive = Color(0xFFD3DEEB);

  /// Ghosted mechanical decoration. Rendered at low opacity behind the header
  /// only, and never over text.
  static const Color headerGhost = Color(0x1A0B3B6F);
}
