/// The app's single [ThemeData]. Light only at this stage — a dark theme is a
/// later-phase decision and is not stubbed out here in a half-baked way.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static ThemeData light() {
    const ColorScheme scheme = ColorScheme.light(
      primary: AppColors.blue600,
      onPrimary: AppColors.white,
      secondary: AppColors.blue500,
      onSecondary: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.navy900,
      error: Color(0xFFB3261E),
      onError: AppColors.white,
      outline: AppColors.borderStrong,
    );

    final TextTheme text = const TextTheme(
      titleLarge: AppTypography.sectionTitle,
      bodyMedium: AppTypography.stubBody,
      bodySmall: AppTypography.projectMeta,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppTypography.fontFamily,
      scaffoldBackgroundColor: AppColors.canvas,
      textTheme: text,
      splashFactory: InkSparkle.splashFactory,
      // The design has no Material elevation tints anywhere; shadows are drawn
      // explicitly per surface.
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      // Semantics: keep the visual focus ring subtle but present for
      // accessibility, since header actions and nav tabs are focusable.
      focusColor: AppColors.blue600.withValues(alpha: 0.12),
    );
  }
}
