/// m25 — Bolt & Thread Identifier.
///
/// Reference: `crops/07-bolt-thread.png` — the approved *entry hub* is
/// preserved (Identify Bolt row, Thread Reference row, common-standards
/// chips); the measurement form below it is the approved "new proposal"
/// from Screen_Specifications m25 (major diameter, pitch/TPI, profile).
///
/// Thread rules: pitch ↔ TPI conversion is exact and user-selectable; the
/// profile selection is a hard filter (no cross-family inference); results
/// state geometry facts only — no torque, load or safety guidance anywhere.
/// The BSP chip honestly opens the Fittings identifier (BSP is a pipe
/// thread, not a fastener standard) instead of pretending the fastener
/// matcher covers it.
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

class FastenerScreen extends ConsumerStatefulWidget {
  const FastenerScreen({super.key});

  @override
  ConsumerState<FastenerScreen> createState() => _FastenerScreenState();
}

class _FastenerScreenState extends ConsumerState<FastenerScreen> {
  late final TextEditingController _diameter;
  late final TextEditingController _pitch;

  LengthUnit _diameterUnit = LengthUnit.millimetre;
  bool _pitchIsTpi = false;
  String _standard = 'all'; // all | metric-coarse | metric-fine | unc | unf
  Map<String, String> _errors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _diameter = TextEditingController();
    _pitch = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _diameterUnit =
          defaultLengthUnitFor(ref.read(unitSystemProvider)));
    });
  }

  @override
  void dispose() {
    _diameter.dispose();
    _pitch.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final Map<String, String> errors = <String, String>{};

    double? parseField(TextEditingController c, {required bool allowTpi}) {
      final UnitResult<double> parsed = parseDecimal(c.text);
      if (parsed is UnitErr<double>) {
        errors[c == _diameter ? 'diameter' : 'pitch'] = switch (parsed.code) {
          UnitErrorCode.empty => 'Required.',
          UnitErrorCode.notANumber => 'Enter a number.',
          _ => 'Check this value.',
        };
        return null;
      }
      return parsed.valueOrNull;
    }

    final double? dia = parseField(_diameter, allowTpi: false);
    final double? pitchRaw = parseField(_pitch, allowTpi: true);
    if (dia != null && dia <= 0) {
      errors['diameter'] = 'Must be greater than zero.';
    }
    if (pitchRaw != null && pitchRaw <= 0) {
      errors['pitch'] = 'Must be greater than zero.';
    }

    setState(() => _errors = errors);
    if (errors.isNotEmpty || dia == null || pitchRaw == null) return;

    final double? majorM = Length.inUnit(dia, _diameterUnit).metres;
    final double? pitchM = _pitchIsTpi
        ? (pitchRaw > 0 ? 0.0254 / pitchRaw : null)
        : Length.millimetres(pitchRaw).metres;
    // tpi is the matcher's display input in the TPI branch; in the metric
    // branch it is never read (the matcher re-derives it from pitchM), so
    // the formula here stays a true conversion just in case.
    final double? tpi = _pitchIsTpi
        ? pitchRaw
        : (pitchRaw > 0 ? 25.4 / pitchRaw : null);

    if (majorM == null || pitchM == null) return;

    final ThreadMatcher matcher =
        ThreadMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(ThreadQuery(
      family: 'fastener',
      majorDiaM: majorM,
      pitchM: _pitchIsTpi ? null : pitchM,
      tpi: _pitchIsTpi ? tpi : null,
      toleranceM: Length.millimetres(0.05).metres,
      subtypes: _standard == 'all'
          ? const <String>{}
          : <String>{_standard},
    ));
    if (!mounted) return;

    final String summary = _pitchIsTpi
        ? '⌀${_fmt(dia)} ${_diameterUnit.symbol} · ${_fmt(pitchRaw)} TPI'
        : '⌀${_fmt(dia)} ${_diameterUnit.symbol} · pitch ${_fmt(pitchRaw)} mm';
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'fastener',
          lookupLabel: summary,
          query: EnteredQuery(
            summary: summary,
            majorDiaM: majorM,
            pitchM: _pitchIsTpi ? null : pitchM,
            toleranceM: Length.millimetres(0.05).metres,
          ),
        );
    context.push(AppRoutes.identifyResults);
  }

  String _fmt(double v) {
    String text = v.toStringAsFixed(3);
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
          title: 'Bolt & Thread Identifier',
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
              data: (CatalogImportOutcome outcome) => !outcome.isSuccess
                  ? CatalogueErrorState(
                      message: outcome.error ?? 'unavailable',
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
        // Approved hub rows.
        _HubRow(
          icon: Icons.bolt_rounded,
          title: 'Identify Bolt',
          subtitle: 'Measure & find thread standard',
          onTap: () {},
        ),
        const SizedBox(height: AppSpacing.md),
        _HubRow(
          icon: Icons.rule_rounded,
          title: 'Thread Reference',
          subtitle: 'Metric · UNC · UNF · BSP',
          onTap: () => context.push(AppRoutes.identifyFastenerReference),
        ),
        const IdentifySectionTitle('Common standards'),
        Wrap(
          spacing: AppSpacing.smm,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            for (final (String label, String value) in const <(String, String)>[
              ('Metric (M)', 'metric-coarse'),
              ('UNC (Coarse)', 'unc'),
              ('UNF (Fine)', 'unf'),
              ('BSP (Pipe)', 'bsp'),
            ])
              ActionChip(
                label: Text(label,
                    style: AppTypography.projectMeta
                        .copyWith(color: AppColors.blue700)),
                onPressed: value == 'bsp'
                    ? () => context.push(AppRoutes.identifyFittings)
                    : () => setState(() => _standard = value),
                backgroundColor: _standard == value
                    ? AppColors.statusInfoBg
                    : AppColors.white,
                side: BorderSide(
                  color: _standard == value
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
        const IdentifySectionTitle('Measure & identify'),
        MeasurementRow(
          symbol: '⌀',
          label: 'Major diameter',
          controller: _diameter,
          unit: _diameterUnit.symbol,
          units: const <String>['mm', 'in'],
          onUnitChanged: (String s) => setState(
              () => _diameterUnit = parseLengthUnit(s).valueOrNull ?? _diameterUnit),
          errorText: _errors['diameter'],
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: MeasurementRow(
                symbol: _pitchIsTpi ? 'n' : 'p',
                label: _pitchIsTpi ? 'Threads per inch' : 'Pitch',
                controller: _pitch,
                unit: _pitchIsTpi ? 'TPI' : 'mm',
                units: const <String>['mm', 'TPI'],
                onUnitChanged: (String s) =>
                    setState(() => _pitchIsTpi = s == 'TPI'),
                errorText: _errors['pitch'],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text('Thread profile', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          itemHeight: null,
          isDense: false,
          value: _standard,
          isExpanded: true,
          decoration: _dropdownDecoration(),
          items: const <DropdownMenuItem<String>>[
            DropdownMenuItem<String>(
                value: 'all', child: Text('Any compiled standard')),
            DropdownMenuItem<String>(
                value: 'metric-coarse', child: Text('Metric coarse')),
            DropdownMenuItem<String>(
                value: 'metric-fine', child: Text('Metric fine')),
            DropdownMenuItem<String>(value: 'unc', child: Text('UNC')),
            DropdownMenuItem<String>(value: 'unf', child: Text('UNF')),
          ],
          onChanged: (String? v) =>
              setState(() => _standard = v ?? _standard),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(label: 'Find candidates', onPressed: _find),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Identification is geometry only: thread angle and standard are '
          'facts from the cited sources — compatibility, torque and load '
          'guidance are never inferred.',
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink500),
        ),
      ],
    );
  }

  InputDecoration _dropdownDecoration() => InputDecoration(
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
      );
}

class _HubRow extends StatelessWidget {
  const _HubRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.blue700),
        title: Text(title, style: AppTypography.projectTitle),
        subtitle: Text(subtitle, style: AppTypography.projectMeta),
        trailing:
            const Icon(Icons.chevron_right_rounded, color: AppColors.ink400),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        ),
      ),
    );
  }
}
