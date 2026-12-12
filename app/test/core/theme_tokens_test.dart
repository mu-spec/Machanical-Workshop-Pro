/// Guards the design tokens against accidental drift from the approved still.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_colors.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/core/theme/app_typography.dart';

void main() {
  test('minimum touch target is 48dp', () {
    expect(AppSpacing.minTouchTarget, 48.0);
  });

  test('body text never goes below the 12.5 floor', () {
    expect(AppTypography.bodyFloor, 12.5);
    expect(AppTypography.cardSubtitle.fontSize, greaterThanOrEqualTo(12.5));
    expect(AppTypography.emptyBody.fontSize, greaterThanOrEqualTo(12.5));
    expect(AppTypography.projectMeta.fontSize, greaterThanOrEqualTo(12.5));
    // Nav labels are specified as 12sp by the owner and are exempt from the
    // body floor by explicit instruction.
    expect(AppTypography.navLabel.fontSize, 12.0);
  });

  test('card gradient is the approved five-stop ramp', () {
    expect(AppColors.cardGradient, hasLength(5));
    expect(AppColors.cardGradientStops, hasLength(5));
    expect(AppColors.cardGradient.first, const Color(0xFF0C79D6));
    expect(AppColors.cardGradient.last, const Color(0xFF012A5C));
  });

  test('selected nav chip uses the approved vertical ramp', () {
    expect(AppColors.navActiveTop, const Color(0xFF076DD1));
    expect(AppColors.navActiveBottom, const Color(0xFF0359AF));
  });

  test('logo brand colour is exact', () {
    expect(AppColors.blue600, const Color(0xFF0057B8));
  });
}
