/// m50 — Cut Plan (2D results). Approved composition (§3.5 + panel
/// reference): back + title "Cut Plan" + subtitle "Optimize material
/// usage and reduce waste"; three white stat cards (Used / Waste /
/// Offcut); white rounded panel with the layout at REAL proportions
/// drawn from solver coordinates; piece-list rows (blue letter chip +
/// name + ×qty, dividers); primary "Export PDF" + secondary "Save
/// Plan". Incomplete and no-solution states are honest: unplaced
/// pieces are listed, nothing is ever marked complete that is not.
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
import '../application/cut_session.dart';
import '../application/cut_runner.dart';
import '../application/plan_service.dart';
import '../application/stock_service.dart';
import '../domain/cut_types.dart';
import '../domain/cut_pdf_writer.dart';
import '../domain/csv_io.dart';
import 'widgets/minfeasible_view.dart';
import 'widgets/solver_layout_painter.dart';

class CutPlanScreen extends ConsumerStatefulWidget {
  const CutPlanScreen({super.key});

  @override
  ConsumerState<CutPlanScreen> createState() => _CutPlanScreenState();
}

class _CutPlanScreenState extends ConsumerState<CutPlanScreen> {
  String? _selectedPieceId;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final CutSessionState session = ref.watch(cutSessionProvider);

    if (session.running) {
      return _runningScaffold(session);
    }
    final CutRunOutcome? outcome = session.outcome;
    if (outcome == null || session.input == null) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('Cut Plan')),
        body: Center(
          child: Text('Run the optimizer from setup to see a layout.',
              style: AppTypography.emptyBody),
        ),
      );
    }
    if (outcome.refusal != null) {
      // No feasible layout — the minfeasible state: each piece listed
      // with an Edit setup action; never claims the pieces fit.
      return MinFeasibleScreen(
        refusal: outcome.refusal!,
        input: session.input!,
      );
    }

    final CutJobInput input = session.input!;
    final CutPlanResult plan = outcome.plan!;
    final PlanMetrics m = plan.metrics;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go(AppRoutes.toolCuttingOptimizer)),
        title: const Text('Cut Plan'),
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
                Text('Cut Plan', style: AppTypography.pageTitle),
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
                      'Setup changed since this layout was produced — '
                      're-run Optimize before saving or exporting.',
                      style: AppTypography.fieldLabel
                          .copyWith(color: AppColors.statusWarningFg),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),

                // ── three stat cards ──────────────────────────────────
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _statCard('Used', '${(m.utilization * 100).toStringAsFixed(1)}%'),
                    const SizedBox(height: AppSpacing.sm),
                    _statCard('Waste', '${(m.wasteFraction * 100).toStringAsFixed(1)}%'),
                    const SizedBox(height: AppSpacing.sm),
                    _statCard('Offcut', '${plan.offcuts.length}'),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // ── layout panel (real solver geometry) ───────────────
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
                            Text('Layout', style: AppTypography.lightCardTitle),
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
                          height: 300,
                          child: ZoomableLayout(
                            child: Layout2DPainterHost(
                              input: input,
                              plan: plan,
                              selectedPieceId: _selectedPieceId,
                            ),
                          ),
                        ),
                        CutLayoutDetails(input: input, plan: plan),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.md,
                          children: <Widget>[
                            _legend(const Color(0xFFBCDBFD), 'Part'),
                            _legend(const Color(0xFFF59E0B), 'Selected'),
                            _legend(const Color(0xFF6B7280), 'Offcut / kerf'),
                            Text('real proportions',
                                style: AppTypography.fieldLabel),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ── piece list ────────────────────────────────────────
                Card(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Column(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                                child: Text('Pieces',
                                    style: AppTypography.lightCardTitle)),
                            Text('${plan.placements.length} placed',
                                style: AppTypography.fieldLabel),
                          ],
                        ),
                      ),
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

                // ── actions ───────────────────────────────────────────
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
                        label: const Text('Save Plan'),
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
                      onPressed: plan.complete
                          ? () => _acceptPlan(input, plan)
                          : null,
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: Text(session.savedPlanId == null
                          ? 'Accept plan (consume stock)'
                          : 'Plan saved — accept to consume stock'),
                    ),
                  ],
                ),
                if (session.savedPlanId != null)
                  Text(
                    'Saved as a persistent plan — reopen restores this exact '
                    'result from the stored payload.',
                    style: AppTypography.fieldLabel,
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: AppSpacing.lg),
                _assumptions(plan),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _runningScaffold(CutSessionState session) {
    final CutRunProgress? p = session.progress;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Cut Plan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const CircularProgressIndicator(),
              const SizedBox(height: AppSpacing.md),
              Text('Solving off the main thread…',
                  style: AppTypography.lightCardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(
                p == null
                    ? 'Preparing the job'
                    : p.total > 0
                        ? '${p.stage.name} — ${p.done}/${p.total}'
                        : p.stage.name,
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
      ),
    );
  }

  Widget _statCard(String label, String value) {
    return Container(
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
  }

  Widget _legend(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 4),
        Text(text, style: AppTypography.fieldLabel),
      ],
    );
  }

  CutJobInput get _input => ref.read(cutSessionProvider).input!;

  Widget _pieceRow(PieceSpec p, CutPlanResult plan) {
    final int placed = plan.placements
        .where((PiecePlacement q) => q.pieceId == p.id)
        .length;
    final bool selected = _selectedPieceId == p.id;
    return InkWell(
      onTap: () => setState(() =>
          _selectedPieceId = selected ? null : p.id),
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
                    65 + (_input.pieces.indexOf(p) % 26)),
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
                style: AppTypography.fieldValue
                    .copyWith(color: AppColors.ink500)),
            Text(
              placed == p.quantity
                  ? 'placed'
                  : '$placed/${p.quantity}',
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

  Widget _assumptions(CutPlanResult plan) {
    return Card(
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
              '(tolerance $kConservationTol); strategy ${plan.strategy}; '
              'no optimality claim.',
              style: AppTypography.fieldLabel,
            ),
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
        dialogTitle: 'Save cut plan PDF',
        fileName: 'cut-plan.pdf',
        bytes: pdf,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(saved == null
                  ? 'Export cancelled.'
                  : 'Cut plan PDF written to $saved')),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF export failed: $e')),
        );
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
        dialogTitle: 'Save cut plan CSV',
        fileName: 'cut-plan.csv',
        bytes: Uint8List.fromList(csv.codeUnits),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(saved == null
                  ? 'Export cancelled.'
                  : 'Cut plan CSV written to $saved')),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('CSV export failed: $e')),
        );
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Plan saved — reopen restores this exact result.')),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _acceptPlan(CutJobInput input, CutPlanResult plan) async {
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
      final StockOpResult result =
          await ref.read(planServiceProvider).acceptPlan(
                planId: planId,
                input: input,
                plan: plan,
              );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.ok
                ? 'Stock consumed atomically; offcuts added to inventory.'
                : 'Accept refused: ${result.message ?? result.status.name}'),
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Accept failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Bridges the painter to the session without importing the controller
/// internals into the paint loop.
class Layout2DPainterHost extends StatelessWidget {
  const Layout2DPainterHost({
    super.key,
    required this.input,
    required this.plan,
    this.selectedPieceId,
  });

  final CutJobInput input;
  final CutPlanResult plan;
  final String? selectedPieceId;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: Layout2DPainter(
        input: input,
        plan: plan,
        selectedPieceId: selectedPieceId,
      ),
      size: Size.infinite,
    );
  }
}
