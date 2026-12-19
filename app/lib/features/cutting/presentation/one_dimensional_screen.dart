/// m49 — 1D layout results: Used / Waste / Offcut stat cards, bars
/// drawn from real solver coordinates (pieces, kerf ticks, trim bands,
/// dashed offcuts), Save plan, Export PDF/CSV, and an explicit unplaced
/// list — never a silent omission.
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../../core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/cut_runner.dart';
import '../application/cut_session.dart';
import '../application/plan_service.dart';
import '../application/stock_service.dart';
import '../domain/cut_pdf_writer.dart';
import '../domain/cut_types.dart';
import '../domain/csv_io.dart';
import 'widgets/minfeasible_view.dart';
import 'widgets/solver_layout_painter.dart';

class OneDimensionalScreen extends ConsumerStatefulWidget {
  const OneDimensionalScreen({super.key});

  @override
  ConsumerState<OneDimensionalScreen> createState() =>
      _OneDimensionalScreenState();
}

class _OneDimensionalScreenState extends ConsumerState<OneDimensionalScreen> {
  String? _selectedPieceId;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final CutSessionState session = ref.watch(cutSessionProvider);

    if (session.running) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('1D Layout')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const CircularProgressIndicator(),
              const SizedBox(height: AppSpacing.md),
              Text('Solving off the main thread…',
                  style: AppTypography.lightCardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(
                session.progress == null
                    ? 'Preparing the job'
                    : '${session.progress!.stage.name}'
                        '${session.progress!.total > 0 ? ' — ${session.progress!.done}/${session.progress!.total}' : ''}',
                style: AppTypography.fieldLabel,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(cutSessionProvider.notifier).cancel(),
                icon: const Icon(Icons.stop, size: 16),
                label: const Text('Cancel'),
              ),
            ],
          ),
        ),
      );
    }

    final CutRunOutcome? outcome = session.outcome;
    if (outcome == null || session.input == null) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('1D Layout')),
        body: Center(
          child: Text('Run the optimizer from setup to see bars.',
              style: AppTypography.emptyBody),
        ),
      );
    }
    if (outcome.refusal != null) {
      return MinFeasibleScreen(
          refusal: outcome.refusal!, input: session.input!);
    }

    final CutJobInput input = session.input!;
    final CutPlanResult plan = outcome.plan!;
    final PlanMetrics m = plan.metrics;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        leading: BackButton(
            onPressed: () => context.go(AppRoutes.toolCuttingOptimizer)),
        title: const Text('1D Layout'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          IconButton(
            tooltip: 'Compare plans',
            onPressed: () => context.push(AppRoutes.toolCuttingCompare),
            icon: const Icon(Icons.compare_arrows),
          ),
          IconButton(
            tooltip: 'Stock & offcuts',
            onPressed: () => context.push(AppRoutes.toolCuttingStock),
            icon: const Icon(Icons.inventory_2_outlined),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('1D Layout', style: AppTypography.pageTitle),
                Text('Optimize material usage and reduce waste',
                    style: AppTypography.pageSubtitle),
                if (session.stale) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.statusWarningBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Setup changed since this layout was produced — re-run '
                      'Optimize before saving or exporting.',
                      style: AppTypography.fieldLabel
                          .copyWith(color: AppColors.statusWarningFg),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _stat('Used', '${(m.utilization * 100).toStringAsFixed(1)}%'),
                    const SizedBox(height: AppSpacing.sm),
                    _stat('Waste', '${(m.wasteFraction * 100).toStringAsFixed(1)}%'),
                    const SizedBox(height: AppSpacing.sm),
                    _stat('Offcut', '${plan.offcuts.length}'),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('Bars', style: AppTypography.lightCardTitle),
                            Text(
                              plan.complete
                                  ? 'Complete · ${plan.strategy}'
                                  : 'Incomplete · ${plan.strategy}',
                              style: AppTypography.statusChip.copyWith(
                                color: plan.complete
                                    ? AppColors.statusSuccessFg
                                    : AppColors.statusWarningFg,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: 220,
                          child: ZoomableLayout(
                            child: CustomPaint(
                              painter: Layout1DPainter(
                                input: input,
                                plan: plan,
                                selectedPieceId: _selectedPieceId,
                              ),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                        CutLayoutDetails(input: input, plan: plan),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Column(
                    children: <Widget>[
                      for (final PieceSpec p in input.pieces)
                        _pieceRow(p, plan),
                      if (!plan.complete) ...<Widget>[
                        const Divider(height: 1),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.statusWarningBg,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Unplaced (${m.unplacedCount}) — this plan is '
                                'NOT complete:',
                                style: AppTypography.fieldLabel
                                    .copyWith(color: AppColors.statusWarningFg),
                              ),
                              for (final UnplacedPiece u in plan.unplaced)
                                Text('  ${u.label} ×${u.missingQty} — ${u.reason}',
                                    style: AppTypography.fieldValue),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    FilledButton.icon(
                        onPressed: _busy || session.stale || !plan.complete
                            ? null
                            : () => _exportPdf(input, plan),
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: const Text('Export PDF'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.blue600,
                          padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md),
                        ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                        onPressed: _busy || session.stale
                            ? null
                            : () => _savePlan(input, plan),
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Save plan'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md),
                        ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextButton.icon(
                      onPressed: _busy || session.stale || !plan.complete
                          ? null
                          : () => _exportCsv(input, plan),
                      icon: const Icon(Icons.table_chart, size: 16),
                      label: const Text('Export CSV'),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextButton.icon(
                      onPressed:
                          plan.complete ? () => _accept(input, plan) : null,
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text('Accept plan'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Card(
                  color: AppColors.surface100,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Assumptions', style: AppTypography.lightCardTitle),
                        const SizedBox(height: AppSpacing.xs),
                        for (final String lim in plan.limitations)
                          Text('· $lim', style: AppTypography.fieldLabel),
                        Text(
                          '· Conservation check error ${plan.conservationError} '
                          '(tolerance $kConservationTol); strategy '
                          '${plan.strategy}; no optimality claim.',
                          style: AppTypography.fieldLabel,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.md, horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: <Widget>[
            Text(label.toUpperCase(),
                style: AppTypography.eyebrow
                    .copyWith(color: AppColors.ink500)),
            const SizedBox(height: AppSpacing.xs),
            Text(value, style: AppTypography.lightCardTitle.copyWith(fontSize: 20)),
          ],
        ),
      );

  Widget _pieceRow(PieceSpec p, CutPlanResult plan) {
    final int placed =
        plan.placements.where((PiecePlacement q) => q.pieceId == p.id).length;
    final bool selected = _selectedPieceId == p.id;
    return InkWell(
      onTap: () => setState(() => _selectedPieceId = selected ? null : p.id),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? AppColors.statusInfoBg : AppColors.white,
          border: const Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(children: <Widget>[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.blue600,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                String.fromCharCode(
                    65 + (ref.read(cutSessionProvider).input!.pieces.indexOf(p) % 26)),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(p.label, style: AppTypography.fieldValue)),
            ]),
            const SizedBox(height: AppSpacing.xs),
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: <Widget>[
            Text('×${p.quantity}',
                style:
                    AppTypography.fieldValue.copyWith(color: AppColors.ink500)),
            Text(
              placed == p.quantity ? 'placed' : '$placed/${p.quantity}',
              style: AppTypography.statusChip.copyWith(
                color: placed == p.quantity
                    ? AppColors.statusSuccessFg
                    : AppColors.statusWarningFg,
              ),
            ),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf(CutJobInput input, CutPlanResult plan) async {
    setState(() => _busy = true);
    try {
      final Uint8List pdf =
          buildCutPdf(input, plan, validatedBy: 'Plan validator v1');
      final Uri? saved = await FilePicker.saveFile(
        dialogTitle: 'Save 1D layout PDF',
        fileName: 'cut-plan-1d.pdf',
        bytes: pdf,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(saved == null
                ? 'Export cancelled.'
                : '1D layout PDF written to $saved')));
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('PDF export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCsv(CutJobInput input, CutPlanResult plan) async {
    setState(() => _busy = true);
    try {
      final String csv = planToCsv(input, plan);
      final Uri? saved = await FilePicker.saveFile(
        dialogTitle: 'Save 1D layout CSV',
        fileName: 'cut-plan-1d.csv',
        bytes: Uint8List.fromList(csv.codeUnits),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(saved == null
                ? 'Export cancelled.'
                : '1D layout CSV written to $saved')));
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('CSV export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePlan(CutJobInput input, CutPlanResult plan) async {
    setState(() => _busy = true);
    try {
      final CutSessionState session = ref.read(cutSessionProvider);
      final String planId = await ref.read(planServiceProvider).savePlan(
            input: input,
            plan: plan,
            strategy: session.strategy ?? 'unknown',
            jobId: session.jobId,
          );
      ref.read(cutSessionProvider.notifier).markSaved(planId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Plan saved — reopen restores this exact result.')));
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept(CutJobInput input, CutPlanResult plan) async {
    setState(() => _busy = true);
    try {
      final CutSessionState session = ref.read(cutSessionProvider);
      final String planId = session.savedPlanId ??
          await ref.read(planServiceProvider).savePlan(
                input: input,
                plan: plan,
                strategy: session.strategy ?? 'unknown',
                jobId: session.jobId,
              );
      final StockOpResult result = await ref
          .read(planServiceProvider)
          .acceptPlan(planId: planId, input: input, plan: plan);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result.ok
              ? 'Stock consumed atomically; offcuts added to inventory.'
              : 'Accept refused: ${result.message ?? result.status.name}'),
        ));
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Accept failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
