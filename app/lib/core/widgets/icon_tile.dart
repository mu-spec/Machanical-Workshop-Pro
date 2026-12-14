/// The rounded-square icon tile used by Settings rows.
///
/// New in Batch 4. The reference (`13-settings.webp`) shows every Settings row
/// led by the same object: a pale-blue rounded square with a blue outline glyph.
/// It is a component rather than inline styling because the same treatment is
/// needed by later phases' list screens, and because the tile's size, radius and
/// colours must not drift between rows that sit on one card.
///
/// The tile is decorative: the row's own text carries the meaning, and the row is
/// exposed to a screen reader as a single labelled control. So the tile is wrapped
/// in `ExcludeSemantics` — a screen reader announcing "Appearance" and then an
/// unlabelled blue square would be noise.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class IconTile extends StatelessWidget {
  const IconTile({
    required this.icon,
    this.size = AppSpacing.settingsIconTile,
    super.key,
  });

  final IconData icon;

  /// The square's side. Defaults to the Settings row size; exposed so the
  /// welcome screen's benefit rows can use the same object at the same size and
  /// stay visually consistent with Settings.
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.settingsTileBg,
          borderRadius: BorderRadius.circular(AppSpacing.settingsIconTileRadius),
        ),
        child: Center(
          // The glyph scales with the tile rather than being fixed, so a caller
          // that enlarges the tile for a hero context does not get a pin-sized
          // icon floating in a large square.
          child: Icon(
            icon,
            size: size * 0.5,
            color: AppColors.settingsTileIcon,
          ),
        ),
      ),
    );
  }
}
