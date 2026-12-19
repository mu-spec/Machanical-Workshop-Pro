/// m20 / m21 — Bearing Finder: By Dimension and By Designation in one
/// segmented shell (the approved reference shows exactly that split).
///
/// Reference: `crops/03-bearing-finder.png`. Composition preserved: back +
/// title + info, segmented control, measurement artwork with d/D/B arrows,
/// four form rows, full-width Find Matches action.
///
/// Implementation rules honoured here:
///
///  * the arrow overlay is drawn from **layout constants** with labels bound
///    to the current field values — rendering never calculates, artwork
///    never bakes values (Screen_Specifications m20);
///  * per-field units default from the persisted `UnitSystem`
///    (`unitSystemProvider` → `defaultLengthUnitFor`), and switching a unit
///    never rewrites what the user typed;
///  * validation produces per-field [ValidationIssue]s (missing, negative,
///    non-finite, outer ≤ bore, implausible range) and keeps all input;
///  * results are published to the shared identify controller and pushed —
///    Back from matches returns to every value intact.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/decimal_input.dart';
import '../../../core/units/display_rounding.dart';
import '../../../core/units/length.dart';
import '../../../core/units/unit_result.dart';
import '../../../core/units/validation.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../settings/domain/unit_system.dart';
import '../application/identify_controller.dart';
import '../application/saved_parts.dart';
import '../domain/bearing_matcher.dart';
import '../domain/identify_types.dart';
import 'identify_widgets.dart';

/// Tolerance presets in canonical metres — labelled in the active display
/// unit so the same selection reads `±0.05 mm` or `±0.002 in`.
const List<Length> kTolerancePresets = <Length>[
  Length.millimetres(0.01),
  Length.millimetres(0.02),
  Length.millimetres(0.05),
  Length.millimetres(0.1),
  Length.millimetres(0.2),
  Length.millimetres(0.5),
];

class BearingFinderScreen extends ConsumerStatefulWidget {
  const BearingFinderScreen({super.key});

  @override
  ConsumerState<BearingFinderScreen> createState() =>
      _BearingFinderScreenState();
}

class _BearingFinderScreenState extends ConsumerState<BearingFinderScreen> {
  late final TextEditingController _bore;
  late final TextEditingController _outer;
  late final TextEditingController _width;
  late final TextEditingController _designation;
  late final TextEditingController _suffix;

  LengthUnit _boreUnit = LengthUnit.millimetre;
  LengthUnit _outerUnit = LengthUnit.millimetre;
  LengthUnit _widthUnit = LengthUnit.millimetre;

  /// Selection index into [kTolerancePresets]; 2 = ±0.05 mm (the reference).
  int _toleranceIndex = 2;

  bool _byDesignation = false;

  Map<String, String> _errors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _bore = TextEditingController();
    _outer = TextEditingController();
    _width = TextEditingController();
    _designation = TextEditingController();
    _suffix = TextEditingController();
    // Seed from the reference's example values only as placeholders, never as
    // entered text — the fields start empty and honest.
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyUnitDefaults());
  }

  void _applyUnitDefaults() {
    if (!mounted) return;
    final LengthUnit unit =
        defaultLengthUnitFor(ref.read(unitSystemProvider));
    setState(() {
      _boreUnit = unit;
      _outerUnit = unit;
      _widthUnit = unit;
    });
  }

  @override
  void dispose() {
    _bore.dispose();
    _outer.dispose();
    _width.dispose();
    _designation.dispose();
    _suffix.dispose();
    super.dispose();
  }

  // ── Validation (units layer only — no guessing) ───────────────────────────

  ({Length bore, Length outer, Length width, LengthTolerance tolerance})?
      _validateDimensions() {
    final Map<String, String> errors = <String, String>{};

    Length? parse(String field, TextEditingController c, LengthUnit unit,
        {bool allowZero = false}) {
      final UnitResult<double> parsed = parseDecimal(c.text);
      if (parsed is UnitErr<double>) {
        errors[field] = switch (parsed.code) {
          UnitErrorCode.empty => 'Required — enter the measured value.',
          UnitErrorCode.notANumber => 'Enter a number (digits and one '
              'decimal separator).',
          UnitErrorCode.notFinite => 'That number cannot be used.',
          _ => 'Check this value.',
        };
        return null;
      }
      final UnitResult<Length> validated = validateEnteredLength(
        field: field,
        entered: parsed.valueOrNull!,
        unit: unit,
        allowZero: allowZero,
      );
      if (validated is UnitErr<Length>) {
        errors[field] = switch (validated.code) {
          UnitErrorCode.negative =>
            'A diameter cannot be negative — check the value.',
          UnitErrorCode.nonPositive =>
            'Must be greater than zero.',
          _ => 'Check this value.',
        };
        return null;
      }
      final Length length = validated.valueOrNull!;
      final ValidationIssue? plausible = validatePlausibleLength(field, length);
      if (plausible != null) {
        errors[field] = plausible.message;
        return null;
      }
      return length;
    }

    final Length? bore = parse('bore', _bore, _boreUnit);
    final Length? outer = parse('outer', _outer, _outerUnit);
    final Length? width = parse('width', _width, _widthUnit);

    final ValidationIssue? cross = validateOuterExceedsBore(
      boreField: 'bore',
      bore: bore,
      outerField: 'outer',
      outer: outer,
    );
    if (cross != null) errors['outer'] = cross.message;

    final LengthTolerance? tolerance =
        LengthTolerance.tryCreate(kTolerancePresets[_toleranceIndex])
            .valueOrNull;

    setState(() => _errors = errors);
    if (errors.isNotEmpty || bore == null || outer == null || width == null ||
        tolerance == null) {
      return null;
    }
    return (bore: bore, outer: outer, width: width, tolerance: tolerance);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _findByDimension() async {
    final valid = _validateDimensions();
    if (valid == null) return;

    final String summary =
        '${_mm(valid.bore)} × ${_mm(valid.outer)} × ${_mm(valid.width)} mm';
    final BearingMatcher matcher =
        BearingMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(
      BearingQuery.byDimension(
        boreM: valid.bore.metres,
        outerM: valid.outer.metres,
        widthM: valid.width.metres,
        toleranceM: valid.tolerance.halfWidth.metres,
      ),
    );
    if (!mounted) return;
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'bearing',
          lookupLabel: '$summary · ±${_mm(valid.tolerance.halfWidth)} mm',
          query: EnteredQuery(
            summary: '$summary · ±${_mm(valid.tolerance.halfWidth)} mm',
            boreM: valid.bore.metres,
            outerM: valid.outer.metres,
            widthM: valid.width.metres,
            toleranceM: valid.tolerance.halfWidth.metres,
          ),
        );
    context.push(AppRoutes.identifyResults);
  }

  Future<void> _findByDesignation() async {
    final Map<String, String> errors = <String, String>{};
    final String raw = _designation.text.trim();
    if (raw.isEmpty) {
      errors['designation'] = 'Required — enter the part designation.';
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    final BearingMatcher matcher =
        BearingMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(
      BearingQuery.byDesignation(
        designation: raw,
        suffix: _suffix.text.trim().isEmpty ? null : _suffix.text.trim(),
      ),
    );
    if (!mounted) return;
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'bearing',
          lookupLabel: raw,
          query: EnteredQuery(summary: 'Designation $raw'),
        );
    context.push(AppRoutes.identifyResults);
  }

  String _mm(Length length) {
    final String text = formatDecimal(length.inMillimetres, decimals: 2);
    return text;
  }

  void _showInfo() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('About bearing search', style: AppTypography.projectTitle),
        content: Text(
          'Candidates come from the bundled, source-reviewed catalogue '
          '(boundary dimensions per ISO 15; closure suffixes per published '
          'manufacturer conventions). Matching is exact within your ± '
          'tolerance — there is no confidence score and no guess. Load '
          'ratings and speed limits are manufacturer-specific and are '
          'deliberately not shown. Candidates are not claimed to be '
          'interchangeable: same envelope ≠ same bearing type.',
          style: AppTypography.projectMeta,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(
          title: 'Bearing Finder',
          onBack: () => context.pop(),
          onInfo: _showInfo,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            child: switch (seed) {
              AsyncError<CatalogImportOutcome>(:final error) =>
                CatalogueErrorState(
                  message: '$error',
                  onRetry: () => ref.invalidate(catalogueSeedProvider),
                ),
              AsyncData<CatalogImportOutcome>(value: final outcome)
                  when !outcome.isSuccess =>
                CatalogueErrorState(
                  message: outcome.error ?? 'catalogue unavailable',
                  onRetry: () => ref.invalidate(catalogueSeedProvider),
                ),
              AsyncData<CatalogImportOutcome>() => _buildForm(),
              _ => const IdentifyLoading(label: 'Loading the catalogue…'),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // ── Segmented shell (m20 / m21) ───────────────────────────────────
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _SegmentChip(
                label: 'By Dimension',
                selected: !_byDesignation,
                onTap: () => setState(() => _byDesignation = false),
            ),
            const SizedBox(height: AppSpacing.smm),
            _SegmentChip(
                label: 'By Designation',
                selected: _byDesignation,
                onTap: () => setState(() => _byDesignation = true),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_byDesignation) _buildDesignationForm() else _buildDimensionForm(),
      ],
    );
  }

  Widget _buildDimensionForm() {
    final LengthUnit toleranceUnit =
        _boreUnit == LengthUnit.millimetre ? LengthUnit.millimetre : LengthUnit.inch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // ── Measurement artwork with data-bound arrows ────────────────────
        Container(
          height: 196,
          decoration: BoxDecoration(
            color: AppColors.surface100,
            borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
            border: Border.all(color: AppColors.border),
          ),
          child: _DimensionArrows(
            boreLabel: _bore.text.trim(),
            outerLabel: _outer.text.trim(),
            widthLabel: _width.text.trim(),
            boreUnit: _boreUnit.symbol,
            outerUnit: _outerUnit.symbol,
            widthUnit: _widthUnit.symbol,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        MeasurementRow(
          symbol: 'd',
          label: 'Inner Diameter',
          controller: _bore,
          unit: _boreUnit.symbol,
          units: const <String>['mm', 'cm', 'in', 'thou'],
          onUnitChanged: (String s) => setState(() =>
              _boreUnit = parseLengthUnit(s).valueOrNull ?? _boreUnit),
          errorText: _errors['bore'],
        ),
        MeasurementRow(
          symbol: 'D',
          label: 'Outer Diameter',
          controller: _outer,
          unit: _outerUnit.symbol,
          units: const <String>['mm', 'cm', 'in', 'thou'],
          onUnitChanged: (String s) => setState(() =>
              _outerUnit = parseLengthUnit(s).valueOrNull ?? _outerUnit),
          errorText: _errors['outer'],
        ),
        MeasurementRow(
          symbol: 'B',
          label: 'Width',
          controller: _width,
          unit: _widthUnit.symbol,
          units: const <String>['mm', 'cm', 'in', 'thou'],
          onUnitChanged: (String s) => setState(() =>
              _widthUnit = parseLengthUnit(s).valueOrNull ?? _widthUnit),
          errorText: _errors['width'],
        ),
        const SizedBox(height: AppSpacing.xs),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Tolerance', style: AppTypography.projectTitle),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius:
                    BorderRadius.circular(AppSpacing.optionChipRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: DropdownButton<int>(
                value: _toleranceIndex,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                items: <DropdownMenuItem<int>>[
                  for (int i = 0; i < kTolerancePresets.length; i++)
                    DropdownMenuItem<int>(
                      value: i,
                      child: Text(
                        // formatTolerance renders the ± sign itself.
                        formatTolerance(
                          toleranceUnit == LengthUnit.millimetre
                              ? kTolerancePresets[i].inMillimetres
                              : kTolerancePresets[i].inInches,
                          toleranceUnit.symbol,
                          decimals: toleranceUnit == LengthUnit.millimetre
                              ? 2
                              : 4,
                        ),
                        style: AppTypography.projectMeta,
                      ),
                    ),
                ],
                onChanged: (int? i) =>
                    setState(() => _toleranceIndex = i ?? _toleranceIndex),
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.ink600, size: 22),
                dropdownColor: AppColors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(
          label: 'Find Matches',
          onPressed: _findByDimension,
        ),
      ],
    );
  }

  Widget _buildDesignationForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: 150,
          decoration: BoxDecoration(
            color: AppColors.surface100,
            borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/images/tools/part-identifier.webp',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Part designation', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: _designation,
          textCapitalization: TextCapitalization.characters,
          style: AppTypography.projectTitle,
          decoration: _fieldDecoration(
            hint: 'e.g. 6204 or 6204-2RS',
            error: _errors['designation'],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Suffix / manufacturer (optional)',
            style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: _suffix,
          textCapitalization: TextCapitalization.characters,
          style: AppTypography.projectTitle,
          decoration: _fieldDecoration(
            hint: 'e.g. 2RS, ZZ — exact variant only',
            error: _errors['suffix'],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(
          label: 'Find Matches',
          onPressed: _findByDesignation,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Suffixes are manufacturer-specific. A variant is only offered '
          'when this catalogue compiles it — nothing is assumed '
          'interchangeable.',
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink500),
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration({required String hint, String? error}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.projectMeta.copyWith(color: AppColors.ink400),
      filled: true,
      fillColor: AppColors.white,
      errorText: error,
      errorMaxLines: 2,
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
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.smm,
      ),
    );
  }
}

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
                )
              : null,
          color: selected ? null : AppColors.surface100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.actionBottom : AppColors.border,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.projectTitle.copyWith(
            color: selected ? AppColors.white : AppColors.ink600,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}

/// d/D/B measurement arrows drawn from layout constants (no baked values);
/// labels bind to the live field text — [boreLabel] etc. Rendering only.
class _DimensionArrows extends StatelessWidget {
  const _DimensionArrows({
    required this.boreLabel,
    required this.outerLabel,
    required this.widthLabel,
    required this.boreUnit,
    required this.outerUnit,
    required this.widthUnit,
  });

  final String boreLabel;
  final String outerLabel;
  final String widthLabel;
  final String boreUnit;
  final String outerUnit;
  final String widthUnit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Image.asset(
                'assets/images/tools/part-identifier.webp',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            // B — top horizontal.
            Positioned(
              top: 6,
              left: constraints.maxWidth * 0.28,
              right: constraints.maxWidth * 0.28,
              child: Column(
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      Expanded(child: _ArrowTick(horizontal: true, flips: true)),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_left_rounded,
                          size: 14, color: AppColors.navy800),
                      Expanded(child: _ArrowTick(horizontal: true)),
                      Icon(Icons.arrow_right_rounded,
                          size: 14, color: AppColors.navy800),
                    ],
                  ),
                  Text(
                    widthLabel.isEmpty ? 'B' : 'B  $widthLabel $widthUnit',
                    style: AppTypography.projectTitle.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            // D — left vertical.
            Positioned(
              left: 6,
              top: constraints.maxHeight * 0.24,
              bottom: constraints.maxHeight * 0.24,
              child: Row(
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      const Icon(Icons.arrow_drop_up_rounded,
                          size: 16, color: AppColors.navy800),
                      Expanded(
                        child: Container(
                          width: 1.5,
                          color: AppColors.navy800,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded,
                          size: 16, color: AppColors.navy800),
                    ],
                  ),
                  RotatedBox(
                    quarterTurns: -1,
                    child: Text(
                      outerLabel.isEmpty ? 'D' : 'D  $outerLabel $outerUnit',
                      style:
                          AppTypography.projectTitle.copyWith(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            // d — right vertical (inner).
            Positioned(
              right: 6,
              top: constraints.maxHeight * 0.36,
              bottom: constraints.maxHeight * 0.36,
              child: Row(
                children: <Widget>[
                  RotatedBox(
                    quarterTurns: 1,
                    child: Text(
                      boreLabel.isEmpty ? 'd' : 'd  $boreLabel $boreUnit',
                      style:
                          AppTypography.projectTitle.copyWith(fontSize: 13),
                    ),
                  ),
                  Column(
                    children: <Widget>[
                      const Icon(Icons.arrow_drop_up_rounded,
                          size: 16, color: AppColors.navy800),
                      Expanded(
                        child: Container(
                          width: 1.5,
                          color: AppColors.navy800,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded,
                          size: 16, color: AppColors.navy800),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ArrowTick extends StatelessWidget {
  const _ArrowTick({required this.horizontal, this.flips = false});

  final bool horizontal;
  final bool flips;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: horizontal ? 1.5 : double.infinity,
      width: horizontal ? double.infinity : 1.5,
      color: AppColors.navy800,
    );
  }
}
