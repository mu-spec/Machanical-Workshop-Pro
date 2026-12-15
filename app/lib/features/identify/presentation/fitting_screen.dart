/// m28 — Fitting Identifier: BSP parallel/tapered, NPT, JIC.
///
/// The connection-type choice is a hard filter over the fitting family —
/// never the fastener family (no cross-family inference). Results state
/// thread form, angle and the standard's sealing *method* as facts from the
/// sources; nothing here implies interchangeability or any pressure rating.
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
import '../domain/identify_types.dart';
import '../domain/thread_matcher.dart';
import 'identify_widgets.dart';

class FittingScreen extends ConsumerStatefulWidget {
  const FittingScreen({super.key});

  @override
  ConsumerState<FittingScreen> createState() => _FittingScreenState();
}

class _FittingScreenState extends ConsumerState<FittingScreen> {
  late final TextEditingController _diameter;
  late final TextEditingController _pitch;

  LengthUnit _diameterUnit = LengthUnit.millimetre;
  bool _pitchIsTpi = true; // pipe threads are read in TPI by convention
  String _connection = 'bsp-parallel';
  final Map<String, String> _errors = <String, String>{};

  static const Map<String, String> _sealingNotes = <String, String>{
    'bsp-parallel':
        'G (parallel) threads seal with a washer, o-ring or bond — the '
        'thread itself does not seal.',
    'bsp-tapered':
        'R (tapered, 1:16) threads typically seal with PTFE tape/paste and '
        'correct torque — no pressure rating is implied.',
    'npt':
        'NPT (60° taper) seals with tape/paste; NPTF dryseal is a different '
        'standard and is not compiled.',
    'jic':
        'JIC uses a 37° flare seat — the seat, not the thread diameter, is '
        'the identifying and sealing feature.',
  };

  @override
  void initState() {
    super.initState();
    _diameter = TextEditingController();
    _pitch = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() =>
          _diameterUnit = defaultLengthUnitFor(ref.read(unitSystemProvider)));
    });
  }

  @override
  void dispose() {
    _diameter.dispose();
    _pitch.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    _errors.clear();
    final UnitResult<double> diaParsed = parseDecimal(_diameter.text);
    final UnitResult<double> pitchParsed = parseDecimal(_pitch.text);

    double? dia;
    double? pitchOrTpi;
    if (diaParsed is UnitErr<double>) {
      _errors['diameter'] =
          diaParsed.code == UnitErrorCode.empty ? 'Required.' : 'Enter a number.';
    } else {
      dia = diaParsed.valueOrNull;
      if (dia != null && dia <= 0) {
        _errors['diameter'] = 'Must be greater than zero.';
        dia = null;
      }
    }
    if (pitchParsed is UnitErr<double>) {
      _errors['pitch'] = pitchParsed.code == UnitErrorCode.empty
          ? 'Required.'
          : 'Enter a number.';
    } else {
      pitchOrTpi = pitchParsed.valueOrNull;
      if (pitchOrTpi != null && pitchOrTpi <= 0) {
        _errors['pitch'] = 'Must be greater than zero.';
        pitchOrTpi = null;
      }
    }

    setState(() {});
    if (_errors.isNotEmpty || dia == null || pitchOrTpi == null) return;

    final double majorM = Length.inUnit(dia, _diameterUnit).metres;
    final ThreadMatcher matcher =
        ThreadMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(ThreadQuery(
      family: 'fitting',
      majorDiaM: majorM,
      pitchM: _pitchIsTpi ? null : Length.millimetres(pitchOrTpi).metres,
      tpi: _pitchIsTpi ? pitchOrTpi : null,
      toleranceM: Length.millimetres(0.05).metres,
      subtypes: <String>{_connection},
    ));
    if (!mounted) return;

    final String summary = _pitchIsTpi
        ? '⌀${_fmt(dia)} ${_diameterUnit.symbol} · ${_fmt(pitchOrTpi)} TPI'
        : '⌀${_fmt(dia)} ${_diameterUnit.symbol} · pitch ${_fmt(pitchOrTpi)} mm';
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'fitting',
          lookupLabel: summary,
          query: EnteredQuery(
            summary: summary,
            majorDiaM: majorM,
            toleranceM: Length.millimetres(0.05).metres,
          ),
        );
    context.push(AppRoutes.identifyResults);
  }

  String _fmt(double v) {
    String text = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 3);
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
        IdentifyHeader(
          title: 'Fitting Identifier',
          onBack: () => context.pop(),
        ),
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
        Text('Connection type', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.smm,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            for (final MapEntry<String, String> entry
                in ThreadStandards.byFamily['fitting']!
                    .map((String s) => MapEntry<String, String>(
                        s, ThreadStandards.labelOf(s))))
              ChoiceChip(
                label: Text(entry.value,
                    style: AppTypography.projectMeta.copyWith(
                      color: _connection == entry.key
                          ? AppColors.white
                          : AppColors.ink600,
                      fontWeight: FontWeight.w700,
                    )),
                selected: _connection == entry.key,
                onSelected: (_) =>
                    setState(() => _connection = entry.key),
                selectedColor: AppColors.blue600,
                backgroundColor: AppColors.white,
                side: BorderSide(
                  color: _connection == entry.key
                      ? AppColors.blue600
                      : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(AppSpacing.optionChipRadius),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.statusInfoBg,
            borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
          ),
          child: Text(
            _sealingNotes[_connection] ?? '',
            style: AppTypography.projectMeta
                .copyWith(color: AppColors.statusInfoFg, fontSize: 12.5),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        MeasurementRow(
          symbol: '⌀',
          label: 'Thread diameter (major)',
          controller: _diameter,
          unit: _diameterUnit.symbol,
          units: const <String>['mm', 'in'],
          onUnitChanged: (String s) => setState(
              () => _diameterUnit = parseLengthUnit(s).valueOrNull ?? _diameterUnit),
          errorText: _errors['diameter'],
        ),
        MeasurementRow(
          symbol: _pitchIsTpi ? 'n' : 'p',
          label: _pitchIsTpi ? 'Threads per inch' : 'Pitch',
          controller: _pitch,
          unit: _pitchIsTpi ? 'TPI' : 'mm',
          units: const <String>['TPI', 'mm'],
          onUnitChanged: (String s) =>
              setState(() => _pitchIsTpi = s == 'TPI'),
          errorText: _errors['pitch'],
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(label: 'Find candidates', onPressed: _find),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Never implied from diameter alone: seat form and thread standard '
          'must both match. This identifier makes no interchangeability or '
          'pressure claim.',
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink500),
        ),
      ],
    );
  }
}
