/// The user's custom formula library — create, evaluate, delete.
///
/// PRD: "custom formula library with sandboxed arithmetic parser, units,
/// input bounds and user-created label; never execute arbitrary code."
/// Nothing on this screen executes what the user types: expressions go
/// through [validateFormulaExpression] (syntax) and [evaluateFormula]
/// (a fixed-shape walk over whitelisted operators and functions). There is
/// no eval, no dynamic code and no path to it — the parser refuses
/// anything outside its grammar before a value is ever produced.
///
/// Every saved formula stores its user-created label, the expression, the
/// declared variables (key, label, unit, min/max bounds) and the output
/// label and unit, exactly as the table documents.
library;

import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/decimal_input.dart';
import '../../../../core/units/display_rounding.dart';
import '../../../../core/units/unit_result.dart';
import '../../../../core/utils/id.dart';
import '../../../../data/database/app_database.dart';
import '../../domain/formula/custom_formula.dart';
import '../widgets/calc_widgets.dart';

class FormulaLibraryScreen extends ConsumerWidget {
  const FormulaLibraryScreen({super.key});

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.toolCalculators);
    }
  }

  void _showInfo(BuildContext context) {
    final String functions =
        (kFormulaFunctions.toList()..sort()).join(', ');
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('How formulas run', style: AppTypography.projectTitle),
        content: SingleChildScrollView(
          child: Text(
            'Expressions are parsed by a fixed arithmetic evaluator — '
            'they are never executed as code. Allowed: numbers, the '
            'variables you declare, + − × ÷, ^, parentheses, and these '
            'functions only: $functions. Constants: pi, e. Each variable '
            'can carry a display unit and inclusive min/max bounds; a '
            'value outside them is refused, not clamped. Dimensional '
            'analysis is not performed — the unit is a label for your '
            'own reading.',
            style: AppTypography.projectMeta,
          ),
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
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CustomFormulaRow>> formulas =
        ref.watch(customFormulasProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('formula-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Calculators',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Custom formulas', style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('formula-info'),
            onPressed: () => _showInfo(context),
            icon: const Icon(Icons.info_outline_rounded),
            color: AppColors.ink600,
            tooltip: 'How formulas run',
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
            child: formulas.when(
              data: (List<CustomFormulaRow> rows) => ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                children: <Widget>[
                  Text(
                    'Your own formulas, evaluated by the sandboxed '
                    'arithmetic parser. Create one with a label, its '
                    'expression, and bounded inputs.',
                    style: AppTypography.pageSubtitle,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (rows.isEmpty)
                    const _EmptyFormulas()
                  else
                    for (final CustomFormulaRow row in rows)
                      _FormulaTile(
                        row: row,
                        onEvaluate: () => showDialog<void>(
                          context: context,
                          builder: (BuildContext context) =>
                              _EvaluateDialog(row: row),
                        ),
                        onDelete: () => ref
                            .read(appDatabaseProvider)
                            .deleteCustomFormula(row.id),
                      ),
                ],
              ),
              loading: () => const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              error: (Object error, StackTrace stack) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Formulas unavailable: $error',
                  style: AppTypography.fieldError,
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('formula-create'),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (BuildContext context) => const _FormulaFormDialog(),
        ),
        backgroundColor: AppColors.blue600,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New formula'),
      ),
    );
  }
}

class _FormulaTile extends StatelessWidget {
  const _FormulaTile({
    required this.row,
    required this.onEvaluate,
    required this.onDelete,
  });

  final CustomFormulaRow row;
  final VoidCallback onEvaluate;
  final VoidCallback onDelete;

  int get _variableCount {
    try {
      final Object? decoded = jsonDecode(row.variablesJson);
      if (decoded is List<Object?>) return decoded.length;
    } on FormatException {
      return 0;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.cardGap),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          key: Key('formula-tile-${row.id}'),
          onTap: onEvaluate,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(row.name, style: AppTypography.optionTitle),
                      const SizedBox(height: 4),
                      Text(
                        row.expression,
                        style: AppTypography.projectMeta.copyWith(
                          fontFamily: 'monospace',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: <Widget>[
                          CalcTag(label: '→ ${row.outputLabel}'),
                          if (row.outputUnit.isNotEmpty)
                            CalcTag(label: row.outputUnit),
                          CalcTag(label: '$_variableCount inputs'),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: Key('formula-delete-${row.id}'),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppColors.ink500,
                  tooltip: 'Delete “${row.name}”',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.ink400,
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyFormulas extends StatelessWidget {
  const _EmptyFormulas();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          const Icon(Icons.functions_rounded, size: 38, color: AppColors.ink400),
          const SizedBox(height: 12),
          Text('No custom formulas yet', style: AppTypography.emptyTitle),
          const SizedBox(height: 6),
          Text(
            'Create one with a label, an arithmetic expression and '
            'bounded inputs — the sandbox validates it before anything '
            'is saved.',
            style: AppTypography.emptyBody,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Create ──────────────────────────────────────────────────────────────────

class _VarEntry {
  _VarEntry()
      : key = TextEditingController(),
        label = TextEditingController(),
        unit = TextEditingController(),
        min = TextEditingController(),
        max = TextEditingController();

  final TextEditingController key;
  final TextEditingController label;
  final TextEditingController unit;
  final TextEditingController min;
  final TextEditingController max;

  void dispose() {
    key.dispose();
    label.dispose();
    unit.dispose();
    min.dispose();
    max.dispose();
  }
}


class _FormulaFormDialog extends ConsumerStatefulWidget {
  const _FormulaFormDialog();

  @override
  ConsumerState<_FormulaFormDialog> createState() =>
      _FormulaFormDialogState();
}

class _FormulaFormDialogState extends ConsumerState<_FormulaFormDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _expression = TextEditingController();
  final TextEditingController _outputLabel = TextEditingController();
  final TextEditingController _outputUnit = TextEditingController();
  final List<_VarEntry> _vars = <_VarEntry>[];

  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _vars.add(_VarEntry());
  }

  @override
  void dispose() {
    _name.dispose();
    _expression.dispose();
    _outputLabel.dispose();
    _outputUnit.dispose();
    for (final _VarEntry v in _vars) {
      v.dispose();
    }
    super.dispose();
  }

  /// Builds the variable list through [FormulaVariable.fromJson] so the
  /// identifier rules (no function/constant shadowing, label and unit
  /// caps) are enforced by the parser's own loader rather than
  /// re-implemented here. Fully blank rows are the editor's convenience,
  /// not variables. Returns an error string for the first bad row.
  ({List<FormulaVariable> variables, String? error}) _buildVariables() {
    final List<FormulaVariable> built = <FormulaVariable>[];
    for (int i = 0; i < _vars.length; i++) {
      final _VarEntry v = _vars[i];
      final bool blank = v.key.text.trim().isEmpty &&
          v.label.text.trim().isEmpty &&
          v.unit.text.trim().isEmpty &&
          v.min.text.trim().isEmpty &&
          v.max.text.trim().isEmpty;
      if (blank) continue;

      double? parseBound(TextEditingController c, String which) {
        final String raw = c.text.trim();
        if (raw.isEmpty) return null;
        final double? parsed =
            double.tryParse(raw.replaceAll(',', '.'));
        if (parsed == null || !parsed.isFinite) {
          throw FormatException(
            'Variable ${i + 1}: $which is not a number.',
          );
        }
        return parsed;
      }

      try {
        final double? min = parseBound(v.min, 'minimum');
        final double? max = parseBound(v.max, 'maximum');
        if (min != null && max != null && min > max) {
          throw FormatException(
            'Variable ${i + 1}: the minimum is above the maximum.',
          );
        }
        final FormulaVariable? variable = FormulaVariable.fromJson(
          <String, Object?>{
            'key': v.key.text.trim(),
            'label': v.label.text.trim(),
            'unit': v.unit.text.trim(),
            'min': min,
            'max': max,
          },
        );
        if (variable == null) {
          throw FormatException(
            'Variable ${i + 1}: “${v.key.text.trim()}” is not a usable '
            'name — letters, digits and underscores only, and never a '
            'function or constant name.',
          );
        }
        built.add(variable);
      } on FormatException catch (e) {
        return (variables: built, error: e.message);
      }
    }
    if (built.isEmpty) {
      return (
        variables: built,
        error: 'Declare at least one input variable.',
      );
    }
    return (variables: built, error: null);
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    final String expression = _expression.text.trim();
    final String outputLabel = _outputLabel.text.trim();
    final String outputUnit = _outputUnit.text.trim();

    if (name.isEmpty || name.length > 80) {
      setState(() => _error = 'Give the formula a name (1–80 characters).');
      return;
    }
    if (expression.isEmpty) {
      setState(() => _error = 'Enter an expression.');
      return;
    }
    if (expression.length > kFormulaMaxExpressionLength) {
      setState(
        () => _error = 'The expression is longer than '
            '$kFormulaMaxExpressionLength characters.',
      );
      return;
    }
    if (outputLabel.isEmpty || outputLabel.length > 80) {
      setState(() => _error = 'Give the result a label (1–80 characters).');
      return;
    }
    if (outputUnit.isEmpty || outputUnit.length > 20) {
      setState(() => _error = 'Give the result a unit (1–20 characters).');
      return;
    }

    final ({List<FormulaVariable> variables, String? error}) vars =
        _buildVariables();
    if (vars.error != null) {
      setState(() => _error = vars.error);
      return;
    }

    // Syntax gate: refuse before saving, never at run time alone.
    final FormulaFailure? failure =
        validateFormulaExpression(expression, vars.variables);
    if (failure != null) {
      setState(() => _error = failure.message);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final DateTime now = DateTime.now();
    await ref.read(appDatabaseProvider).insertCustomFormula(
          CustomFormulasCompanion.insert(
            id: newUuidV4(),
            name: name,
            expression: expression,
            variablesJson: jsonEncode(
              <Object?>[
                for (final FormulaVariable v in vars.variables) v.toJson(),
              ],
            ),
            outputLabel: outputLabel,
            outputUnit: outputUnit,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(content: Text('Formula “$name” saved.')),
    );
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.fieldLabel.copyWith(color: AppColors.ink400),
      isDense: true,
      filled: true,
      fillColor: AppColors.white,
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
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        borderSide: const BorderSide(color: AppColors.blue600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('New formula', style: AppTypography.projectTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: const Key('formula-name'),
                controller: _name,
                maxLength: 80,
                style: AppTypography.fieldValue,
                decoration: _decoration('Name — how the formula is listed')
                    .copyWith(counterText: ''),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('formula-expression'),
                controller: _expression,
                maxLines: 3,
                style: AppTypography.fieldValue.copyWith(
                  fontFamily: 'monospace',
                ),
                decoration: _decoration(
                  'Expression, e.g. width * height * density',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('formula-output-label'),
                      controller: _outputLabel,
                      maxLength: 80,
                      style: AppTypography.fieldValue,
                      decoration: _decoration('Result label')
                          .copyWith(counterText: ''),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(
                      key: const Key('formula-output-unit'),
                      controller: _outputUnit,
                      maxLength: 20,
                      style: AppTypography.fieldValue,
                      decoration:
                          _decoration('Result unit').copyWith(counterText: ''),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Inputs', style: AppTypography.fieldSectionLabel),
              const SizedBox(height: 6),
              for (int i = 0; i < _vars.length; i++)
                _varRow(i),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('formula-add-var'),
                  onPressed: () => setState(() => _vars.add(_VarEntry())),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.blue600,
                    minimumSize: const Size(
                      AppSpacing.minTouchTarget,
                      AppSpacing.minTouchTarget,
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add input'),
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                CalcNoticeCard(
                  kind: CalcNoticeKind.issue,
                  title: 'Not saved',
                  lines: <String>[_error!],
                ),
              ],
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 4),
        FilledButton(
          key: const Key('formula-save'),
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blue600,
            foregroundColor: AppColors.white,
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
          ),
          child: const Text('Save formula'),
        ),
      ],
    );
  }

  Widget _varRow(int i) {
    final _VarEntry v = _vars[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
        decoration: BoxDecoration(
          color: AppColors.surface50,
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: TextField(
                    key: Key('formula-var-key-$i'),
                    controller: v.key,
                    style: AppTypography.fieldValue.copyWith(
                      fontFamily: 'monospace',
                    ),
                    decoration: _decoration('key'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    key: Key('formula-var-label-$i'),
                    controller: v.label,
                    style: AppTypography.fieldValue,
                    decoration: _decoration('label'),
                  ),
                ),
                IconButton(
                  key: Key('formula-var-remove-$i'),
                  onPressed: _vars.length <= 1
                      ? null
                      : () => setState(() {
                            v.dispose();
                            _vars.removeAt(i);
                          }),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: AppColors.ink500,
                  tooltip: 'Remove input ${i + 1}',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: Key('formula-var-unit-$i'),
                    controller: v.unit,
                    style: AppTypography.fieldValue,
                    decoration: _decoration('unit'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: Key('formula-var-min-$i'),
                    controller: v.min,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: AppTypography.fieldValue,
                    decoration: _decoration('min'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: Key('formula-var-max-$i'),
                    controller: v.max,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: AppTypography.fieldValue,
                    decoration: _decoration('max'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Evaluate ────────────────────────────────────────────────────────────────

class _EvaluateDialog extends StatefulWidget {
  const _EvaluateDialog({required this.row});

  final CustomFormulaRow row;

  @override
  State<_EvaluateDialog> createState() => _EvaluateDialogState();
}

class _EvaluateDialogState extends State<_EvaluateDialog> {
  final List<FormulaVariable> _variables = <FormulaVariable>[];
  final List<TextEditingController> _values = <TextEditingController>[];
  String? _decodeError;
  String? _failure;
  double? _result;

  @override
  void initState() {
    super.initState();
    try {
      final Object? decoded = jsonDecode(widget.row.variablesJson);
      if (decoded is! List<Object?>) {
        _decodeError = 'The stored inputs for this formula could not be '
            'read, so it will not be evaluated.';
        return;
      }
      for (final Object? item in decoded) {
        final FormulaVariable? variable = FormulaVariable.fromJson(item);
        if (variable == null) {
          _decodeError = 'One of the stored inputs is no longer valid, '
              'so this formula will not be evaluated.';
          _variables.clear();
          _values.clear();
          return;
        }
        _variables.add(variable);
        _values.add(TextEditingController());
      }
    } on FormatException {
      _decodeError = 'The stored inputs for this formula could not be '
          'read, so it will not be evaluated.';
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _values) {
      c.dispose();
    }
    super.dispose();
  }

  void _evaluate() {
    final Map<String, double> values = <String, double>{};
    for (int i = 0; i < _variables.length; i++) {
      final String raw = _values[i].text.trim();
      final UnitResult<double> parsed =
          parseDecimal(raw.isEmpty ? '' : raw);
      if (parsed.errorOrNull != null || parsed.valueOrNull == null) {
        setState(() {
          _result = null;
          _failure = raw.isEmpty
              ? '${_variables[i].label} is required.'
              : '“$raw” is not a number for ${_variables[i].label}.';
        });
        return;
      }
      values[_variables[i].key] = parsed.valueOrNull!;
    }

    final FormulaEvaluation evaluation = evaluateFormula(
      widget.row.expression,
      _variables,
      values,
    );
    setState(() {
      if (evaluation.isValid) {
        _result = evaluation.value;
        _failure = null;
      } else {
        _result = null;
        _failure = evaluation.failure?.message ?? 'The formula was refused.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final CustomFormulaRow row = widget.row;
    return AlertDialog(
      title: Text(row.name, style: AppTypography.projectTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(row.expression,
                  style: AppTypography.fieldValue
                      .copyWith(fontFamily: 'monospace')),
              const SizedBox(height: 4),
              Text(
                'Parsed by the sandboxed arithmetic evaluator — never '
                'executed as code.',
                style: AppTypography.projectMeta,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_decodeError != null)
                CalcNoticeCard(
                  kind: CalcNoticeKind.issue,
                  title: 'Cannot evaluate',
                  lines: <String>[_decodeError!],
                )
              else ...<Widget>[
                for (int i = 0; i < _variables.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.smm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          '${_variables[i].label} '
                          '(${_variables[i].unit})',
                          style: AppTypography.fieldLabel,
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          key: Key('formula-eval-input-$i'),
                          controller: _values[i],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.right,
                          style: AppTypography.fieldValue,
                          decoration: InputDecoration(
                            hintText: _boundsHint(_variables[i]),
                            hintStyle: AppTypography.fieldLabel
                                .copyWith(color: AppColors.ink400),
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.smm,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.optionChipRadius,
                              ),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.optionChipRadius,
                              ),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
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
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                CalcPrimaryButton(
                  key: const Key('formula-evaluate'),
                  label: 'Evaluate',
                  icon: Icons.play_arrow_rounded,
                  onPressed: _evaluate,
                ),
              ],
              if (_failure != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                CalcNoticeCard(
                  kind: CalcNoticeKind.issue,
                  title: 'Refused',
                  lines: <String>[_failure!],
                ),
              ],
              if (_result != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface100,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.optionChipRadius,
                    ),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: CalcResultRow(
                    key: const Key('formula-eval-result'),
                    label: row.outputLabel,
                    value: formatDecimal(_result!),
                    unit: row.outputUnit,
                    primary: true,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  String _boundsHint(FormulaVariable v) {
    if (v.min != null && v.max != null) {
      return '${formatDecimal(v.min!)} – ${formatDecimal(v.max!)}';
    }
    if (v.min != null) return '≥ ${formatDecimal(v.min!)}';
    if (v.max != null) return '≤ ${formatDecimal(v.max!)}';
    return 'value';
  }
}
