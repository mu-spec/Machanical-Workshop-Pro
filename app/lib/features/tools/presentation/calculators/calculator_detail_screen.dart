/// The one calculator template — every registry calculator opens here.
///
/// PRD build requirement, honoured in order down the page:
///   * contextual diagram — code-drawn from the spec's `diagram` key and,
///     after a run, from the canonical inputs that produced it;
///   * labeled inputs with per-field unit selectors and select pills;
///   * Calculate → [runCalculation] — the same engine the acceptance tests
///     drive, so the screen can never disagree with the fixtures;
///   * result — primary value first, then the remaining outputs, then the
///     honest warnings and notes the engine attaches;
///   * details — equation, assumptions, limitations, sources, formula
///     version and the source-reviewed (never "signed off") status;
///   * save/export to project, reusable presets, calculation history.
///
/// Reopening a saved result restores the original entered text, per-field
/// units, select choices and output units, re-runs the current formula and
/// states the stored formula version beside the current one — so a result
/// saved under an older formula is visibly not the same claim.
library;

import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:drift/drift.dart' show Value;

import '../../../../core/providers/app_providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/display_rounding.dart';
import '../../../../core/units/validation.dart';
import '../../../../core/utils/id.dart';
import '../../../../data/database/app_database.dart';
import '../../../../features/home/domain/project.dart';
import '../../application/calculation_runner.dart';
import '../../domain/calculators/calculator_spec.dart';
import '../../domain/calculators/registry.dart';
import '../widgets/calc_widgets.dart';
import 'calculator_diagrams.dart';

class CalculatorDetailScreen extends ConsumerStatefulWidget {
  const CalculatorDetailScreen({
    required this.calculatorId,
    this.runId,
    super.key,
  });

  /// Registry id — may dangle if a calculator is ever retired; the screen
  /// then says so instead of pretending.
  final String calculatorId;

  /// History row to reopen (`?run=<id>`), from the history screen.
  final String? runId;

  @override
  ConsumerState<CalculatorDetailScreen> createState() =>
      _CalculatorDetailScreenState();
}

class _CalculatorDetailScreenState
    extends ConsumerState<CalculatorDetailScreen> {
  CalculatorSpec? _spec;

  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};
  final Map<String, String> _units = <String, String>{};
  final Map<String, String> _selects = <String, String>{};
  final Map<String, String> _outputUnits = <String, String>{};

  Map<String, String> _errors = <String, String>{};
  List<ValidationIssue> _engineIssues = <ValidationIssue>[];
  CalcRun? _run;

  /// Formula version of the run reopened from history (null for live runs).
  String? _savedVersion;

  /// Fingerprint of the last saved result — stops a double-tap saving twice.
  String? _savedFingerprint;

  final TextEditingController _presetName = TextEditingController();

  @override
  void initState() {
    super.initState();
    _spec = calculatorById(widget.calculatorId);
    final CalculatorSpec? spec = _spec;
    if (spec != null) {
      for (final CalcInputSpec input in spec.inputs) {
        if (input.selectOptions != null) {
          _selects[input.key] = input.selectOptions!.first;
          continue;
        }
        _controllers[input.key] = TextEditingController();
        final String unit = (input.exampleUnit != null &&
                input.units.contains(input.exampleUnit))
            ? input.exampleUnit!
            : input.units.first;
        _units[input.key] = unit;
      }
      for (final CalcOutputSpec output in spec.outputs) {
        _outputUnits[output.key] = output.units.first;
      }
    }
    if (widget.runId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadRun(widget.runId!);
      });
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _controllers.values) {
      c.dispose();
    }
    _presetName.dispose();
    super.dispose();
  }

  // ── Run ───────────────────────────────────────────────────────────────────

  void _calculate() {
    final CalculatorSpec? spec = _spec;
    if (spec == null) return;
    final CalcRun run = runCalculation(
      spec,
      entered: <String, String>{
        for (final MapEntry<String, TextEditingController> e
            in _controllers.entries)
          e.key: e.value.text,
      },
      units: _units,
      selects: _selects,
      outputUnits: _outputUnits,
    );
    final Map<String, String> errors = <String, String>{};
    final List<ValidationIssue> engine = <ValidationIssue>[];
    for (final ValidationIssue issue in run.issues) {
      if (issue.field == spec.id) {
        engine.add(issue);
      } else {
        errors[issue.field] = issue.message;
      }
    }
    setState(() {
      _errors = errors;
      _engineIssues = engine;
      _run = run.isValid ? run : null;
    });
  }

  String _fingerprint() => jsonEncode(<Object?>[
        <String, String>{
          for (final MapEntry<String, TextEditingController> e
              in _controllers.entries)
            e.key: e.value.text,
        },
        _units,
        _selects,
        _outputUnits,
      ]);

  // ── Reopen ────────────────────────────────────────────────────────────────

  Future<void> _loadRun(String runId) async {
    final CalculatorSpec? spec = _spec;
    if (spec == null) return;
    final CalculationHistoryRow? row =
        await ref.read(appDatabaseProvider).getCalculationById(runId);
    if (!mounted || row == null || row.calculatorId != spec.id) return;

    try {
      final Object? inputsRaw = jsonDecode(row.inputsJson);
      final Object? selectsRaw = jsonDecode(row.selectsJson);
      final Object? outputsRaw = jsonDecode(row.outputsJson);
      setState(() {
        if (inputsRaw is Map<String, dynamic>) {
          inputsRaw.forEach((String key, Object? value) {
            final TextEditingController? c = _controllers[key];
            if (c == null || value is! Map<String, dynamic>) return;
            final Object? raw = value['value'];
            if (raw is String) c.text = raw;
            final Object? unit = value['unit'];
            if (unit is String && _units.containsKey(key)) {
              _units[key] = unit;
            }
          });
        }
        if (selectsRaw is Map<String, dynamic>) {
          selectsRaw.forEach((String key, Object? value) {
            if (value is String && _selects.containsKey(key)) {
              final CalcInputSpec? input = spec.inputs
                  .where((CalcInputSpec i) => i.key == key)
                  .firstOrNull;
              if (input?.selectOptions?.contains(value) ?? false) {
                _selects[key] = value;
              }
            }
          });
        }
        if (outputsRaw is Map<String, dynamic>) {
          outputsRaw.forEach((String key, Object? value) {
            if (value is Map<String, dynamic>) {
              final Object? unit = value['unit'];
              if (unit is String && _outputUnits.containsKey(key)) {
                _outputUnits[key] = unit;
              }
            }
          });
        }
        _errors = <String, String>{};
        _engineIssues = <ValidationIssue>[];
        _savedVersion = row.formulaVersion;
      });
      _calculate();
      // Mark the recomputed result as already saved (same fingerprint).
      setState(() => _savedFingerprint = _fingerprint());
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('That saved result could not be read.'),
        ),
      );
    }
  }

  // ── Save / export ─────────────────────────────────────────────────────────

  Future<void> _save({String? projectId}) async {
    final CalculatorSpec? spec = _spec;
    final CalcRun? run = _run;
    if (spec == null || run == null) return;
    final DateTime now = DateTime.now();
    await ref.read(appDatabaseProvider).insertCalculation(
          CalculationHistoryCompanion.insert(
            id: newUuidV4(),
            calculatorId: spec.id,
            title: spec.title,
            formulaVersion: spec.version,
            inputsJson: jsonEncode(<String, Object?>{
              for (final MapEntry<String, TextEditingController> e
                  in _controllers.entries)
                e.key: <String, Object?>{
                  'value': e.value.text,
                  'unit': _units[e.key],
                },
            }),
            selectsJson: jsonEncode(_selects),
            outputsJson: jsonEncode(<String, Object?>{
              for (final MapEntry<String, DisplayedResult> e
                  in run.displayed.entries)
                e.key: e.value.toJson(),
            }),
            projectId: Value<String?>(projectId),
            createdAt: now,
          ),
        );
    if (!mounted) return;
    setState(() => _savedFingerprint = _fingerprint());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          projectId == null
              ? 'Result saved to this calculator’s history.'
              : 'Result saved and linked to the project.',
        ),
      ),
    );
  }

  Future<void> _saveToProject() async {
    final Project? project = await showDialog<Project>(
      context: context,
      builder: (BuildContext context) => const _ProjectPickerDialog(),
    );
    if (project == null || !mounted) return;
    await _save(projectId: project.id);
  }

  // ── Presets ───────────────────────────────────────────────────────────────

  Future<void> _savePreset() async {
    final CalculatorSpec? spec = _spec;
    if (spec == null) return;
    final String name = _presetName.text.trim();
    if (name.isEmpty || name.length > 80) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a preset name (1–80 characters).')),
      );
      return;
    }
    final DateTime now = DateTime.now();
    await ref.read(appDatabaseProvider).insertPreset(
          CalcPresetsCompanion.insert(
            id: newUuidV4(),
            calculatorId: spec.id,
            name: name,
            inputsJson: jsonEncode(<String, Object?>{
              for (final MapEntry<String, TextEditingController> e
                  in _controllers.entries)
                e.key: <String, Object?>{
                  'value': e.value.text,
                  'unit': _units[e.key],
                },
            }),
            selectsJson: jsonEncode(_selects),
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (!mounted) return;
    _presetName.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Preset “$name” saved.')),
    );
  }

  void _applyPreset(CalcPresetRow row) {
    final CalculatorSpec? spec = _spec;
    if (spec == null) return;
    try {
      final Object? inputsRaw = jsonDecode(row.inputsJson);
      final Object? selectsRaw = jsonDecode(row.selectsJson);
      setState(() {
        if (inputsRaw is Map<String, dynamic>) {
          inputsRaw.forEach((String key, Object? value) {
            final TextEditingController? c = _controllers[key];
            if (c == null || value is! Map<String, dynamic>) return;
            final Object? raw = value['value'];
            if (raw is String) c.text = raw;
            final Object? unit = value['unit'];
            if (unit is String && _units.containsKey(key)) {
              _units[key] = unit;
            }
          });
        }
        if (selectsRaw is Map<String, dynamic>) {
          selectsRaw.forEach((String key, Object? value) {
            if (value is String && _selects.containsKey(key)) {
              _selects[key] = value;
            }
          });
        }
        _errors = <String, String>{};
        _engineIssues = <ValidationIssue>[];
        _savedVersion = null;
        _savedFingerprint = null;
      });
      _calculate();
    } on FormatException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That preset could not be read.')),
      );
    }
  }

  // ── Chrome ────────────────────────────────────────────────────────────────

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.toolCalculators);
    }
  }

  void _showInfo() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('About these calculators', style: AppTypography.projectTitle),
        content: Text(
          'Every formula here is source-reviewed against the cited '
          'reference and carries its own assumptions and limitations — '
          'shown on each calculator. Nothing is signed off: a signed-off '
          'status would need a named reviewer and a documented citation. '
          'Results are idealised where the assumptions say so; they are '
          'not a substitute for a designed, checked calculation.',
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final CalculatorSpec? spec = _spec;
    if (spec == null) {
      return _UnavailableScreen(calculatorId: widget.calculatorId, onBack: _back);
    }

    final AsyncValue<List<CalcPresetRow>> presets =
        ref.watch(presetsProvider(spec.id));
    final CalcRun? run = _run;
    final bool alreadySaved =
        run != null && _savedFingerprint == _fingerprint();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('calculator-detail-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Calculators',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Calculator', style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('calculator-detail-history'),
            onPressed: () =>
                context.push(AppRoutes.calculatorHistory(spec.id)),
            icon: const Icon(Icons.history_rounded),
            color: AppColors.navy900,
            tooltip: 'Calculation history',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
          IconButton(
            key: const Key('calculator-detail-info'),
            onPressed: _showInfo,
            icon: const Icon(Icons.info_outline_rounded),
            color: AppColors.ink600,
            tooltip: 'About these calculators',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: <Widget>[
                Text(spec.title, style: AppTypography.pageTitle),
                const SizedBox(height: AppSpacing.sm),
                // ── Contextual diagram ──────────────────────────────────
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface100,
                    borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
                    border: Border.all(color: AppColors.border),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: CalculatorDiagram(
                    key: const Key('calculator-diagram'),
                    diagramKey: spec.diagram,
                    input: run?.canonicalInputs,
                  ),
                ),
                const SizedBox(height: 10),
                Text(spec.description, style: AppTypography.pageSubtitle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    CalcTag(label: 'Formula v${spec.version}'),
                    const CalcTag(
                      label: 'Source-reviewed · not signed off',
                      tone: CalcTagTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // ── Inputs ──────────────────────────────────────────────
                CalcSectionCard(
                  heading: 'Inputs',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final CalcInputSpec input in spec.inputs)
                        if (input.selectOptions != null)
                          CalcSelectRow(
                            key: Key('calc-select-${input.key}'),
                            label: input.label,
                            options: input.selectOptions!,
                            value: _selects[input.key] ??
                                input.selectOptions!.first,
                            onChanged: (String value) =>
                                setState(() => _selects[input.key] = value),
                            errorText: _errors[input.key],
                          )
                        else
                          CalcInputRow(
                            key: Key('calc-input-${input.key}'),
                            label: input.label,
                            controller: _controllers[input.key]!,
                            unit: _units[input.key]!,
                            units: input.units,
                            onUnitChanged: (String value) =>
                                setState(() => _units[input.key] = value),
                            errorText: _errors[input.key],
                            hint: input.exampleValue == null
                                ? null
                                : formatDecimal(input.exampleValue!),
                          ),
                      const SizedBox(height: AppSpacing.sm),
                      CalcPrimaryButton(
                        key: const Key('calculator-calculate'),
                        label: 'Calculate',
                        icon: Icons.calculate_outlined,
                        onPressed: _calculate,
                      ),
                    ],
                  ),
                ),
                if (_engineIssues.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  CalcNoticeCard(
                    kind: CalcNoticeKind.issue,
                    title: 'Check the inputs',
                    lines: <String>[
                      for (final ValidationIssue issue in _engineIssues)
                        issue.message,
                    ],
                  ),
                ],

                // ── Result ───────────────────────────────────────────────
                if (run != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  CalcSectionCard(
                    heading: 'Result',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final CalcOutputSpec output in spec.outputs)
                          if (run.displayed.containsKey(output.key))
                            CalcResultRow(
                              key: Key('calc-result-${output.key}'),
                              label: output.label,
                              value:
                                  run.displayed[output.key]!.formatted,
                              unit: run.displayed[output.key]!.unit,
                              primary: output.primary,
                            ),
                        if (run.outcome != null &&
                            run.outcome!.warnings.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          CalcNoticeCard(
                            kind: CalcNoticeKind.warning,
                            title: 'Idealised result',
                            lines: run.outcome!.warnings,
                          ),
                        ],
                        if (run.outcome != null &&
                            run.outcome!.notes.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          CalcNoticeCard(
                            title: 'About this result',
                            lines: run.outcome!.notes,
                          ),
                        ],
                        if (_savedVersion != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          CalcNoticeCard(
                            title: 'Reopened from history',
                            lines: <String>[
                              _savedVersion == spec.version
                                  ? 'Saved with formula v$_savedVersion '
                                      '(current). Inputs, units and select '
                                      'choices were restored and the '
                                      'calculation re-run.'
                                  : 'Saved with formula v$_savedVersion; '
                                      'this calculator now runs v'
                                      '${spec.version}. The numbers above '
                                      'come from the current formula — '
                                      're-check anything that must match '
                                      'the original exactly.',
                            ],
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            OutlinedButton(
                                key: const Key('calculator-save'),
                                onPressed: alreadySaved
                                    ? null
                                    : () => _save(),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(
                                    AppSpacing.minTouchTarget,
                                  ),
                                  foregroundColor: AppColors.blue600,
                                  disabledForegroundColor: AppColors.ink400,
                                  side: const BorderSide(
                                    color: AppColors.borderStrong,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.action,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  alreadySaved ? 'Saved' : 'Save result',
                                ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton(
                                key: const Key('calculator-save-project'),
                                onPressed: _saveToProject,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(
                                    AppSpacing.minTouchTarget,
                                  ),
                                  foregroundColor: AppColors.blue600,
                                  side: const BorderSide(
                                    color: AppColors.borderStrong,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.action,
                                    ),
                                  ),
                                ),
                                child: const Text('To project…'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // ── Presets ──────────────────────────────────────────────
                const SizedBox(height: AppSpacing.md),
                CalcSectionCard(
                  heading: 'Presets',
                  child: presets.when(
                    data: (List<CalcPresetRow> rows) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (rows.isEmpty)
                          Text(
                            'No presets yet. Fill the inputs, then save '
                            'this setup to reuse it.',
                            style: AppTypography.emptyBody,
                          )
                        else
                          for (final CalcPresetRow row in rows)
                            _PresetRow(
                              row: row,
                              onApply: () => _applyPreset(row),
                              onDelete: () => ref
                                  .read(appDatabaseProvider)
                                  .deletePreset(row.id),
                            ),
                        const SizedBox(height: AppSpacing.sm),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            TextField(
                                key: const Key('preset-name'),
                                controller: _presetName,
                                maxLength: 80,
                                style: AppTypography.fieldValue,
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: 'Preset name',
                                  hintStyle: AppTypography.fieldLabel
                                      .copyWith(color: AppColors.ink400),
                                  isDense: true,
                                  filled: true,
                                  fillColor: AppColors.white,
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.smm,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.optionChipRadius,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.optionChipRadius,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.optionChipRadius,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.blue600,
                                    ),
                                  ),
                                ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton(
                                key: const Key('preset-save'),
                                onPressed: _savePreset,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.blue600,
                                  side: const BorderSide(
                                    color: AppColors.borderStrong,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.action,
                                    ),
                                  ),
                                ),
                                child: const Text('Save'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    loading: () => const SizedBox(height: 48),
                    error: (Object error, StackTrace stack) => Text(
                      'Presets unavailable: $error',
                      style: AppTypography.fieldError,
                    ),
                  ),
                ),

                // ── Details ──────────────────────────────────────────────
                const SizedBox(height: AppSpacing.md),
                CalcSectionCard(
                  heading: 'Details',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface100,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.optionChipRadius,
                          ),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          spec.formulaText,
                          style: AppTypography.fieldValue.copyWith(
                            height: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text('Assumptions',
                          style: AppTypography.fieldSectionLabel),
                      const SizedBox(height: 4),
                      for (final String text in spec.assumptions)
                        CalcBulletLine(text: text),
                      const SizedBox(height: AppSpacing.xs),
                      Text('Limitations',
                          style: AppTypography.fieldSectionLabel),
                      const SizedBox(height: 4),
                      for (final String text in spec.limitations)
                        CalcBulletLine(text: text),
                      const SizedBox(height: AppSpacing.xs),
                      Text('References',
                          style: AppTypography.fieldSectionLabel),
                      const SizedBox(height: 4),
                      for (final String text in spec.sources)
                        CalcBulletLine(text: text),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          CalcTag(label: 'Formula v${spec.version}'),
                          const CalcTag(
                            label: 'Source-reviewed · not signed off',
                            tone: CalcTagTone.info,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.row,
    required this.onApply,
    required this.onDelete,
  });

  final CalcPresetRow row;
  final VoidCallback onApply;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: AppColors.surface50,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        child: InkWell(
          key: Key('preset-row-${row.id}'),
          onTap: onApply,
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(row.name, style: AppTypography.optionTitle),
                  ),
                  IconButton(
                    key: Key('preset-delete-${row.id}'),
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: AppColors.ink500,
                    tooltip: 'Delete preset “${row.name}”',
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectPickerDialog extends ConsumerWidget {
  const _ProjectPickerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Project>> projects =
        ref.watch(allProjectsForSearchProvider);
    return AlertDialog(
      title: Text('Save to project', style: AppTypography.projectTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: projects.when(
          data: (List<Project> rows) => rows.isEmpty
              ? Text(
                  'No projects yet. Create one first, then export the '
                  'result to it.',
                  style: AppTypography.projectMeta,
                )
              : SizedBox(
                height: MediaQuery.sizeOf(context).height * .5,
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    for (final Project project in rows)
                      ListTile(
                        key: Key('export-project-${project.id}'),
                        title: Text(project.name,
                            style: AppTypography.optionTitle),
                        subtitle: Text(
                          'Created ${_date(project.createdAt)}',
                          style: AppTypography.projectMeta,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).pop(project),
                      ),
                  ],
                ),
              ),
          loading: () => const SizedBox(
            height: 72,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (Object error, StackTrace stack) => Text(
            'Projects unavailable: $error',
            style: AppTypography.fieldError,
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class _UnavailableScreen extends StatelessWidget {
  const _UnavailableScreen({required this.calculatorId, required this.onBack});

  final String calculatorId;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Calculators', style: AppTypography.sectionTitle),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.calculate_outlined,
                  size: 40, color: AppColors.ink400),
              const SizedBox(height: 12),
              Text('Calculator not available', style: AppTypography.emptyTitle),
              const SizedBox(height: 6),
              Text(
                '“$calculatorId” is not in the current registry. It may '
                'have been retired — pick one from the library instead.',
                style: AppTypography.emptyBody,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.blue600,
                  side: const BorderSide(color: AppColors.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.action),
                  ),
                ),
                child: const Text('Back to Calculators'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
