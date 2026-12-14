/// One selectable measurement-system card.
///
/// Reference: `Welcome_Units_V2.png` screen 02. Selected state is a brand-blue
/// border over a pale-blue fill with a filled radio; unselected is a hairline and a
/// hollow radio. The three unit chips (`mm kg N`) are part of the approved copy, so
/// they come from [UnitSystem.chips] rather than being spelled out again here.
///
/// Accessibility: the card is one radio button with one label, not a pile of text
/// and a stray circle. `Semantics` carries `checked` so TalkBack announces
/// "selected" without needing to interpret the ring colour.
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
import '../../domain/unit_system.dart';

class UnitOptionCard extends StatelessWidget {
  const UnitOptionCard({
    required this.system,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final UnitSystem system;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // `inMutuallyExclusiveGroup` is what makes a screen reader say "radio
      // button" and read the selected state, rather than announcing two unrelated
      // buttons.
      inMutuallyExclusiveGroup: true,
      checked: selected,
      selected: selected,
      button: true,
      container: true,
      label: '${system.label}. ${system.description}',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.optionSelectedBg : AppColors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
          side: BorderSide(
            color: selected
                ? AppColors.optionSelectedBorder
                : AppColors.optionBorder,
            // The selected card is visibly heavier, which is how the reference
            // distinguishes it at a glance and at a distance.
            width: selected ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            // A floor, not a height: at 200% the card grows.
            constraints: const BoxConstraints(minHeight: 88),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(system.label, style: AppTypography.optionTitle),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          system.description,
                          style: AppTypography.optionBody,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        // The chips wrap rather than shrinking, so three symbols
                        // stay legible at 320dp and 200%.
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: <Widget>[
                            for (final String unit in system.chips)
                              _UnitChip(label: unit),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _Radio(selected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnitChip extends StatelessWidget {
  const _UnitChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.optionChipPadH,
        vertical: AppSpacing.optionChipPadV,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface100,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(label, style: AppTypography.unitChip),
    );
  }
}

/// A radio ring drawn rather than borrowed from `Radio`, whose tap handling and
/// own semantics would sit inside the card's Semantics node and confuse the
/// announced state.
class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    const double size = 22;
    return Padding(
      // Optical alignment with the title's cap height.
      padding: const EdgeInsets.only(top: 2),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? AppColors.blue600 : AppColors.white,
          border: Border.all(
            color: selected ? AppColors.blue600 : AppColors.borderStrong,
            width: selected ? 0 : 1.6,
          ),
        ),
        child: selected
            ? const Center(
                child: Icon(Icons.check_rounded, size: 14, color: AppColors.white),
              )
            : null,
      ),
    );
  }
}
