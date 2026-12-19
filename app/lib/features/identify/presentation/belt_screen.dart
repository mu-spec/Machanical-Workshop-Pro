/// m27 — Belt Finder: profile + top width, with the length-convention
/// selector the reference requires and the ISO 4184 length conversion.
///
/// The convention dropdown exists because the approved form has it — and
/// because choosing a convention is how the user *declares* what they
/// measured. A length is echoed exactly as entered (never silently reinterpreted);
/// when a compiled profile is chosen, the match result states what that length
/// means on each of the published bases for that profile — as the documented
/// ISO 4184 convention factors, never as an exact physical measurement.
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
import '../../../data/repositories/catalog_repository.dart';
import '../../settings/domain/unit_system.dart';
import '../application/identify_controller.dart';
import '../application/saved_parts.dart';
import '../domain/belt_matcher.dart';
import '../domain/identify_types.dart';
import 'identify_widgets.dart';

class BeltScreen extends ConsumerStatefulWidget {
  const BeltScreen({super.key});

  @override
  ConsumerState<BeltScreen> createState() => _BeltScreenState();
}

class _BeltScreenState extends ConsumerState<BeltScreen> {
  late final TextEditingController _topWidth;
  late final TextEditingController _length;

  LengthUnit _unit = LengthUnit.millimetre;
  String _profile = ''; // '' = any
  String _convention = 'inside';
  final Map<String, String> _errors = <String, String>{};

  static const List<String> _profiles = <String>[
    '',
    'SPZ',
    'SPA',
    'SPB',
    'SPC',
    'A',
    'B',
    'C',
  ];

  @override
  void initState() {
    super.initState();
    _topWidth = TextEditingController();
    _length = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() =>
          _unit = defaultLengthUnitFor(ref.read(unitSystemProvider)));
    });
  }

  @override
  void dispose() {
    _topWidth.dispose();
    _length.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c, String field,
      {bool optional = false}) {
    if (c.text.trim().isEmpty && optional) {
      _errors.remove(field);
      return null;
    }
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
    if (_profile.isEmpty && _topWidth.text.trim().isEmpty) {
      setState(() => _errors['topWidth'] =
          'Choose a profile or enter the measured top width.');
      return;
    }

    final double? topWidth = _parse(_topWidth, 'topWidth', optional: true);
    final double? length = _parse(_length, 'length', optional: true);
    if (_errors.isNotEmpty || topWidth == null && _profile.isEmpty) {
      setState(() {});
      return;
    }

    final double tolerance = Length.millimetres(0.05).metres;
    final BeltQuery query = BeltQuery(
      profileDesignation: _profile.isEmpty ? null : _profile,
      topWidthM:
          topWidth == null ? null : Length.inUnit(topWidth, _unit).metres,
      lengthM: length == null ? null : Length.inUnit(length, _unit).metres,
      lengthConvention: length == null ? null : _convention,
      toleranceM: tolerance,
    );

    final BeltMatcher matcher =
        BeltMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(query);
    if (!mounted) return;

    final String summary = <String>[
      if (_profile.isNotEmpty) _profile,
      if (topWidth != null)
        'top ${_fmt(topWidth)} ${_unit.symbol}',
      if (length != null)
        'length ${_fmt(length)} ${_unit.symbol} ($_convention)',
    ].join(' · ');

    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'belt',
          lookupLabel: summary,
          query: EnteredQuery(
            summary: summary,
            topWidthM: topWidth == null
                ? null
                : Length.inUnit(topWidth, _unit).metres,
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
        IdentifyHeader(title: 'Belt Finder', onBack: () => context.pop()),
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
        Text('Belt family (profile)', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          itemHeight: null,
          isDense: false,
          value: _profile,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: 'Select profile',
            filled: true,
            fillColor: AppColors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.smm,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
          items: <DropdownMenuItem<String>>[
            const DropdownMenuItem<String>(
              value: '',
              child: Text('Any compiled profile'),
            ),
            for (final String p in _profiles.skip(1))
              DropdownMenuItem<String>(value: p, child: Text(p)),
          ],
          onChanged: (String? v) => setState(() => _profile = v ?? ''),
        ),
        const SizedBox(height: AppSpacing.lg),
        MeasurementRow(
          symbol: 'W',
          label: 'Top width',
          controller: _topWidth,
          unit: _unit.symbol,
          units: const <String>['mm', 'in'],
          onUnitChanged: (String s) =>
              setState(() => _unit = parseLengthUnit(s).valueOrNull ?? _unit),
          errorText: _errors['topWidth'],
        ),
        MeasurementRow(
          symbol: 'L',
          label: 'Length',
          controller: _length,
          unit: _unit.symbol,
          units: const <String>['mm', 'in'],
          onUnitChanged: (String s) =>
              setState(() => _unit = parseLengthUnit(s).valueOrNull ?? _unit),
          errorText: _errors['length'],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text('Length convention', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          itemHeight: null,
          isDense: false,
          value: _convention,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.smm,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
          items: const <DropdownMenuItem<String>>[
            DropdownMenuItem<String>(
                value: 'inside', child: Text('Inside length (Li)')),
            DropdownMenuItem<String>(
                value: 'outside', child: Text('Outside length (Lo)')),
            DropdownMenuItem<String>(
                value: 'effective', child: Text('Effective length (Le)')),
            DropdownMenuItem<String>(
                value: 'pitch', child: Text('Pitch length (Lp)')),
          ],
          onChanged: (String? v) =>
              setState(() => _convention = v ?? _convention),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(label: 'Find candidates', onPressed: _find),
        const SizedBox(height: AppSpacing.md),
        Text(
          'A length entered here is echoed exactly as measured — choose the '
          'convention that matches how you took it. When a profile is selected '
          'and the catalogue includes its length relationship, the result '
          'states what the length means on all four bases — the ISO 4184 '
          'length factors are documented conventions from the standard and '
          'the cited manufacturer tables, not a guarantee of any particular '
          'belt\'s construction; verify the maker\'s own table before ordering.',
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink500),
        ),
      ],
    );
  }
}
