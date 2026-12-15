/// m26 — Seal Finder: profile-driven fields (O-ring vs oil seal), honest
/// suitability boundary.
///
/// Fields depend on the selected profile exactly as the specification
/// requires: O-ring → ID + cross-section; oil seal → ID + OD + width.
/// Invalid dimension pairs (OD ≤ ID) are rejected before any query runs, and
/// every result carries the standing note that dimensions never establish
/// material/temperature/fluid/pressure/speed suitability.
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
import '../../../core/units/length.dart';
import '../../../core/units/unit_result.dart';
import '../../../core/units/validation.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../settings/domain/unit_system.dart';
import '../application/identify_controller.dart';
import '../application/saved_parts.dart';
import '../domain/identify_types.dart';
import '../domain/seal_matcher.dart';
import 'identify_widgets.dart';

class SealScreen extends ConsumerStatefulWidget {
  const SealScreen({super.key});

  @override
  ConsumerState<SealScreen> createState() => _SealScreenState();
}

class _SealScreenState extends ConsumerState<SealScreen> {
  late final TextEditingController _id;
  late final TextEditingController _extra1; // CS or OD
  late final TextEditingController _extra2; // width (oil seal)

  LengthUnit _unit = LengthUnit.millimetre;
  bool _oilSeal = false;
  final Map<String, String> _errors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _id = TextEditingController();
    _extra1 = TextEditingController();
    _extra2 = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() =>
          _unit = defaultLengthUnitFor(ref.read(unitSystemProvider)));
    });
  }

  @override
  void dispose() {
    _id.dispose();
    _extra1.dispose();
    _extra2.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c, String field) {
    final UnitResult<double> parsed = parseDecimal(c.text);
    if (parsed is UnitErr<double>) {
      setState(() {
        _errors[field] = switch (parsed.code) {
          UnitErrorCode.empty => 'Required.',
          UnitErrorCode.notANumber => 'Enter a number.',
          _ => 'Check this value.',
        };
      });
      return null;
    }
    final double value = parsed.valueOrNull!;
    if (value <= 0) {
      setState(() => _errors[field] = 'Must be greater than zero.');
      return null;
    }
    _errors.remove(field);
    return value;
  }

  Future<void> _find() async {
    _errors.clear();
    final double? idMm = _parse(_id, 'id');
    final double? e1 = _parse(_extra1, 'extra1');
    final double? e2 = _oilSeal ? _parse(_extra2, 'extra2') : 0;

    if (idMm == null || e1 == null || (!_oilSeal ? false : e2 == null)) {
      setState(() {});
      return;
    }

    // Cross-field plausibility for oil seals (OD must exceed ID).
    if (_oilSeal) {
      final ValidationIssue? cross = validateOuterExceedsBore(
        boreField: 'id',
        bore: Length.millimetres(idMm),
        outerField: 'od',
        outer: Length.millimetres(e1),
      );
      if (cross != null) {
        setState(() => _errors['extra1'] = cross.message);
        return;
      }
    }

    final double tolerance = Length.millimetres(0.05).metres;
    final SealQuery query = _oilSeal
        ? SealQuery.oilSeal(
            boreM: Length.millimetres(idMm).metres,
            outerM: Length.millimetres(e1).metres,
            widthM: Length.millimetres(e2!).metres,
            toleranceM: tolerance,
          )
        : SealQuery.oRing(
            boreM: Length.millimetres(idMm).metres,
            crossSectionM: Length.millimetres(e1).metres,
            toleranceM: tolerance,
          );

    final SealMatcher matcher =
        SealMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(query);
    if (!mounted) return;

    final String summary = _oilSeal
        ? 'ID ${_fmt(idMm)} × OD ${_fmt(e1)} × W ${_fmt(e2!)} mm'
        : 'ID ${_fmt(idMm)} × CS ${_fmt(e1)} mm';
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'seal',
          lookupLabel: summary,
          query: EnteredQuery(
            summary: summary,
            boreM: Length.millimetres(idMm).metres,
            crossSectionM: _oilSeal ? null : Length.millimetres(e1).metres,
            outerM: _oilSeal ? Length.millimetres(e1).metres : null,
            widthM: _oilSeal ? Length.millimetres(e2!).metres : null,
            toleranceM: tolerance,
          ),
        );
    context.push(AppRoutes.identifyResults);
  }

  String _fmt(double v) {
    String text = v.toStringAsFixed(2);
    if (text.contains('.')) {
      text =
          text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(title: 'Seal Finder', onBack: () => context.pop()),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            child: seed.when(
              loading: () => const IdentifyLoading(),
              error: (Object e, StackTrace _) => CatalogueErrorState(
                message: '$e',
                onRetry: () => ref.invalidate(catalogueSeedProvider),
              ),
              data: (CatalogImportOutcome o) => !o.isSuccess
                  ? CatalogueErrorState(
                      message: o.error ?? 'unavailable',
                      onRetry: () => ref.invalidate(catalogueSeedProvider),
                    )
                  : _buildForm(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Seal type', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: <Widget>[
            Expanded(
              child: _ProfileChip(
                label: 'O-ring (metric)',
                selected: !_oilSeal,
                onTap: () => setState(() => _oilSeal = false),
              ),
            ),
            const SizedBox(width: AppSpacing.smm),
            Expanded(
              child: _ProfileChip(
                label: 'Oil seal (TC)',
                selected: _oilSeal,
                onTap: () => setState(() => _oilSeal = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        MeasurementRow(
          symbol: 'ID',
          label: 'Inner diameter',
          controller: _id,
          unit: _unit.symbol,
          units: const <String>['mm', 'in'],
          onUnitChanged: (String s) =>
              setState(() => _unit = parseLengthUnit(s).valueOrNull ?? _unit),
          errorText: _errors['id'],
        ),
        MeasurementRow(
          symbol: _oilSeal ? 'OD' : 'CS',
          label: _oilSeal ? 'Outer diameter' : 'Cross-section',
          controller: _extra1,
          unit: _unit.symbol,
          units: const <String>['mm', 'in'],
          onUnitChanged: (String s) =>
              setState(() => _unit = parseLengthUnit(s).valueOrNull ?? _unit),
          errorText: _errors['extra1'],
        ),
        if (_oilSeal)
          MeasurementRow(
            symbol: 'W',
            label: 'Width',
            controller: _extra2,
            unit: _unit.symbol,
            units: const <String>['mm', 'in'],
            onUnitChanged: (String s) => setState(
                () => _unit = parseLengthUnit(s).valueOrNull ?? _unit),
            errorText: _errors['extra2'],
          ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(label: 'Find candidates', onPressed: _find),
        const SizedBox(height: AppSpacing.md),
        Text(
          SealMatcher.suitabilityNote,
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink500),
        ),
      ],
    );
  }
}

class _ProfileChip extends StatelessWidget {
  const _ProfileChip({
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
      borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
                )
              : null,
          color: selected ? null : AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
          border: Border.all(
            color: selected ? AppColors.actionBottom : AppColors.border,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.projectTitle.copyWith(
            color: selected ? AppColors.white : AppColors.ink600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
