/// Per-calculator calculation history: what was saved, with which formula
/// version, and a tap to reopen it.
///
/// Reopening pushes the calculator template with `?run=<id>`; the detail
/// screen restores the original entered text, units and select choices,
/// re-runs the current formula and states the stored formula version next
/// to the current one. A row whose calculator has been retired keeps its
/// honest "no longer available" state instead of vanishing.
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
import '../../../../core/units/calculation_units.dart';
import '../../../../core/units/display_rounding.dart';
import '../../../../data/database/app_database.dart';
import '../../domain/calculators/calculator_spec.dart';
import '../../domain/calculators/registry.dart';

class CalculationHistoryScreen extends ConsumerWidget {
  const CalculationHistoryScreen({required this.calculatorId, super.key});

  final String calculatorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CalculationHistoryRow>> history =
        ref.watch(calculationHistoryProvider(calculatorId));
    final CalculatorSpec? spec = calculatorById(calculatorId);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('history-back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.calculatorDetail(calculatorId));
            }
          },
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to calculator',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: Text(
          spec == null ? 'History' : '${spec.title} history',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: history.when(
              data: (List<CalculationHistoryRow> rows) => rows.isEmpty
                  ? const _EmptyHistory()
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.cardGap),
                      itemBuilder: (BuildContext context, int index) {
                        final CalculationHistoryRow row = rows[index];
                        return _HistoryRow(
                          row: row,
                          spec: spec,
                          onOpen: () => context.push(
                            '${AppRoutes.calculatorDetail(calculatorId)}'
                            '?run=${row.id}',
                          ),
                          onDelete: () => ref
                              .read(appDatabaseProvider)
                              .deleteCalculation(row.id),
                        );
                      },
                    ),
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child:
                      CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              error: (Object error, StackTrace stack) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'History unavailable: $error',
                  style: AppTypography.fieldError,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.row,
    required this.spec,
    required this.onOpen,
    required this.onDelete,
  });

  final CalculationHistoryRow row;
  final CalculatorSpec? spec;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  /// The headline number for the list: primary output when the calculator
  /// still exists, else nothing — a retired calculator shows its title and
  /// date only, never a fabricated value.
  String? _headline() {
    final CalculatorSpec? s = spec;
    if (s == null) return null;
    final Object? outputs;
    try {
      outputs = _decodeOutputs();
    } on FormatException {
      return null;
    }
    if (outputs is! Map<String, dynamic> || outputs.isEmpty) return null;

    // Prefer the calculator's declared primary output when it was stored.
    String? key;
    for (final CalcOutputSpec output in s.outputs) {
      if (output.primary && outputs.containsKey(output.key)) {
        key = output.key;
        break;
      }
    }
    key ??= outputs.keys.first;

    final CalcOutputSpec? output = s.outputs
        .where((CalcOutputSpec o) => o.key == key)
        .firstOrNull;
    final Object? entry = outputs[key];
    if (output == null || entry is! Map<String, dynamic>) return null;
    final Object? canonical = entry['value'];
    final Object? unit = entry['unit'];
    if (canonical is! num || unit is! String) return null;
    try {
      final double inUnit =
          unitFor(output.dimension, unit).fromCanonical(canonical.toDouble());
      return '${formatDecimal(inUnit)} $unit';
    } on ArgumentError {
      return null;
    }
  }

  Object? _decodeOutputs() => jsonDecode(row.outputsJson);

  @override
  Widget build(BuildContext context) {
    final String? headline = _headline();
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        key: Key('history-row-${row.id}'),
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(row.title, style: AppTypography.optionTitle),
                      const SizedBox(height: 3),
                      Text(
                        '${_date(row.createdAt)} · formula v'
                        '${row.formulaVersion}'
                        '${spec == null ? ' · no longer available' : ''}',
                        style: AppTypography.projectMeta,
                      ),
                      if (headline != null) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          headline,
                          style: AppTypography.detailValue.copyWith(
                            color: AppColors.blue800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  key: Key('history-delete-${row.id}'),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppColors.ink500,
                  tooltip: 'Delete this saved result',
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

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          const Icon(Icons.history_rounded, size: 38, color: AppColors.ink400),
          const SizedBox(height: 12),
          Text('No saved results yet', style: AppTypography.emptyTitle),
          const SizedBox(height: 6),
          Text(
            'Run a calculation, then press Save result — every saved '
            'result reopens with its original inputs, units and formula '
            'version.',
            style: AppTypography.emptyBody,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
