/// Shared building blocks for every Phase 02 identify screen.
///
/// Visual rules: approved tokens only (white-and-blue, Manrope, gutter 18,
/// radius 14 for cards / 7 for chips), existing artwork only, and the
/// light-surface text tokens; Home artwork uses separate white styles.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

/// Page header with back path: `← Title` (+ optional info affordance),
/// matching the reference composition on every finder screen.
class IdentifyHeader extends StatelessWidget {
  const IdentifyHeader({
    super.key,
    required this.title,
    this.onBack,
    this.onInfo,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onInfo;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutterCompact,
        AppSpacing.md,
        AppSpacing.gutterCompact,
        AppSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          if (onBack != null)
            Semantics(
              button: true,
              label: 'Back',
              child: InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(AppSpacing.minTouchTarget / 2),
                child: const Padding(
                  padding: EdgeInsets.all(AppSpacing.xs),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.navy900,
                    size: 26,
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: AppSpacing.xs),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              title,
              style: AppTypography.pageTitle,
            ),
          ),
          if (trailing != null) trailing!,
          if (onInfo != null)
            Semantics(
              button: true,
              label: 'About this screen',
              child: InkWell(
                onTap: onInfo,
                borderRadius: BorderRadius.circular(AppSpacing.minTouchTarget / 2),
                child: const Padding(
                  padding: EdgeInsets.all(AppSpacing.xs),
                  child: Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.ink600,
                    size: 24,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The primary gradient action (Find Matches / Search catalogue) — same
/// gradient stops as the approved action surfaces.
class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.search_rounded,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final bool active = enabled && onPressed != null;
    final VoidCallback? handler = active ? onPressed : null;
    return Semantics(
      button: true,
      enabled: active,
      label: label,
      child: InkWell(
        onTap: handler,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: 1,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.onboardingActionHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.smm,
            ),
            decoration: BoxDecoration(
              gradient: active ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
              ) : null,
              color: active ? null : AppColors.surface100,
              borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
              boxShadow: active ? <BoxShadow>[
                BoxShadow(
                  color: AppColors.actionBottom.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ] : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, color: active ? AppColors.white : AppColors.ink600, size: 20),
                const SizedBox(width: AppSpacing.smm),
                Flexible(
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: AppTypography.actionLabel.copyWith(
                          color: active ? AppColors.white : AppColors.ink600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A measurement entry row: `d  Inner Diameter   [ 20 ] [ mm ▾ ]`.
///
/// The unit selector is per field (a tolerance in mm next to an inch
/// diameter is legal in a workshop), defaulted from the persisted
/// `UnitSystem` by the screen. Entered text is never rewritten by this
/// widget — preserving input is the caller's state, this is just the view.
class MeasurementRow extends StatelessWidget {
  const MeasurementRow({
    super.key,
    required this.symbol,
    required this.label,
    required this.controller,
    required this.unit,
    required this.units,
    required this.onUnitChanged,
    this.errorText,
    this.keyboardType = const TextInputType.numberWithOptions(decimal: true),
    this.hint,
  });

  final String symbol;
  final String label;
  final TextEditingController controller;
  final String unit;
  final List<String> units;
  final ValueChanged<String> onUnitChanged;
  final String? errorText;
  final TextInputType keyboardType;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.smm),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool stacked = constraints.maxWidth < 350 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3;
          final Widget input = TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            textAlign: TextAlign.right,
            style: AppTypography.fieldValue,
            decoration: InputDecoration(
              hintText: hint ?? '—',
              hintStyle: AppTypography.projectMeta.copyWith(color: AppColors.ink400),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.smm,
              ),
              filled: true,
              fillColor: AppColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
                borderSide: const BorderSide(color: AppColors.blue600),
              ),
            ),
          );
          final Widget unitSelector = _UnitDropdown(
            value: unit, units: units, onChanged: onUnitChanged,
          );
          final Widget labelWidget = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 26),
                child: Text(symbol, style: AppTypography.projectTitle),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(label, style: AppTypography.projectMeta)),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (stacked) ...<Widget>[
                labelWidget,
                const SizedBox(height: AppSpacing.xs),
                Row(children: <Widget>[
                  Expanded(child: input),
                  const SizedBox(width: AppSpacing.sm),
                  unitSelector,
                ]),
              ] else
                Row(children: <Widget>[
                  Expanded(child: labelWidget),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(width: 96, child: input),
                  const SizedBox(width: AppSpacing.xs),
                  unitSelector,
                ]),
              if (errorText != null && errorText!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(errorText!, style: AppTypography.fieldError),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _UnitDropdown extends StatelessWidget {
  const _UnitDropdown({
    required this.value,
    required this.units,
    required this.onChanged,
  });

  final String value;
  final List<String> units;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: units.contains(value) ? value : units.first,
        items: <DropdownMenuItem<String>>[
          for (final String unit in units)
            DropdownMenuItem<String>(
              value: unit,
              child: Text(unit, style: AppTypography.projectMeta),
            ),
        ],
        onChanged: (String? next) {
          if (next != null) onChanged(next);
        },
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        icon: const Icon(Icons.keyboard_arrow_down_rounded,
            color: AppColors.ink600, size: 22),
        dropdownColor: AppColors.white,
      ),
    );
  }
}

/// White result/candidate card: artwork thumb, designation, description,
/// evidence line, optional Best-Match badge, optional compare checkbox.
class CandidateCard extends StatelessWidget {
  const CandidateCard({
    super.key,
    required this.designation,
    required this.description,
    required this.evidence,
    required this.onTap,
    this.badge,
    this.reasons = const <String>[],
    this.compareCount = 0,
    this.selectedForCompare = false,
    this.onCompareToggled,
    this.compareEnabled = true,
    this.assetPath = 'assets/images/tools/part-identifier.webp',
  });

  final String designation;
  final String description;
  final String evidence;
  final VoidCallback onTap;
  final String? badge;
  final List<String> reasons;
  final int compareCount;
  final bool selectedForCompare;
  final VoidCallback? onCompareToggled;
  final bool compareEnabled;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(
          color: badge != null ? AppColors.blue600 : AppColors.border,
          width: badge != null ? 1.5 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.shadowNavy.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Existing artwork, contain-fitted — never cropped, never new.
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.settings_suggest_outlined,
                      color: AppColors.ink500,
                      size: 40,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (badge != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.optionChipPadH,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: <Color>[
                              AppColors.actionTop,
                              AppColors.actionBottom,
                            ],
                          ),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.optionChipRadius),
                        ),
                        child: Text(
                          badge!,
                          style: AppTypography.eyebrow.copyWith(
                            color: AppColors.white,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    Text(designation, style: AppTypography.projectTitle),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: AppTypography.projectMeta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (evidence.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        evidence,
                        style: AppTypography.projectMeta.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy800,
                        ),
                      ),
                    ],
                    for (final String reason in reasons.take(2)) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        '• $reason',
                        style: AppTypography.projectMeta.copyWith(
                          fontSize: 12,
                          color: AppColors.ink500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onCompareToggled != null)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xs),
                  child: Semantics(
                    button: true,
                    toggled: selectedForCompare,
                    label: 'Compare $designation',
                    child: InkWell(
                      onTap: compareEnabled ? onCompareToggled : null,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Icon(
                          selectedForCompare
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          color: selectedForCompare
                              ? AppColors.blue600
                              : AppColors.ink400,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(left: AppSpacing.xs, top: AppSpacing.xs),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.ink400,
                    size: 22,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The m30 "No verified match" state — text and icon, input retained
/// upstream, one honest way back.
class NoMatchState extends StatelessWidget {
  const NoMatchState({
    super.key,
    required this.explanation,
    required this.onEditSearch,
  });

  final String explanation;
  final VoidCallback onEditSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.xl,
        AppSpacing.xxl,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.search_off_rounded, color: AppColors.ink500, size: 36),
          const SizedBox(height: AppSpacing.md),
          Text('No verified match', style: AppTypography.emptyTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(explanation, style: AppTypography.emptyBody),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            onPressed: onEditSearch,
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: const Text('Edit search'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.blue700,
              side: const BorderSide(color: AppColors.blue600),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.smm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Honest loading state for catalogue-backed queries (bounded spinner is
/// the app's own; widget tests use bounded pumps, never pumpAndSettle).
class IdentifyLoading extends StatelessWidget {
  const IdentifyLoading({super.key, this.label = 'Searching the catalogue…'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.blue600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(label, style: AppTypography.projectMeta),
          ],
        ),
      ),
    );
  }
}

/// Catalogue load failure — the seed outcome's honest error, with retry.
class CatalogueErrorState extends StatelessWidget {
  const CatalogueErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.statusWarningBg,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.statusWarningFg.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Parts catalogue unavailable',
            style: AppTypography.projectTitle
                .copyWith(color: AppColors.statusWarningFg),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'The bundled catalogue could not be loaded, so no part can be '
            'searched right now. Nothing is shown from memory or guessed. '
            '($message)',
            style: AppTypography.projectMeta.copyWith(color: AppColors.ink600),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.statusWarningFg,
              side: BorderSide(color: AppColors.statusWarningFg.withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Section heading used by finder forms and the reference list.
class IdentifySectionTitle extends StatelessWidget {
  const IdentifySectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.lg,
        bottom: AppSpacing.smm,
      ),
      child: Text(text, style: AppTypography.sectionTitle),
    );
  }
}
