/// Cutting optimizer module landing: entry tiles (setup, stock,
/// compare) plus saved jobs — reopening one restores its ORIGINAL
/// saved result from the stored payload, never a recomputation.
library;

import 'package:flutter/material.dart';
import '../../../core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/cut_session.dart';
import '../application/plan_service.dart';
import '../../../data/database/app_database.dart';

class CutHomeScreen extends ConsumerWidget {
  const CutHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlanService plans = ref.watch(planServiceProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Cutting Optimizer'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Card(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Cut Plan', style: AppTypography.pageTitle),
                        Text('Optimize material usage and reduce waste',
                            style: AppTypography.pageSubtitle),
                        const SizedBox(height: AppSpacing.md),
                        _tile(
                          context,
                          icon: Icons.settings_suggest,
                          title: 'Cut job setup',
                          subtitle: 'Layout 1D/2D, stock, kerf, pieces, CSV',
                          onTap: () =>
                              context.push(AppRoutes.toolCuttingSetup),
                        ),
                        _tile(
                          context,
                          icon: Icons.inventory_2_outlined,
                          title: 'Stock & offcuts',
                          subtitle:
                              'Sheets, bars, reusable offcuts, movement log',
                          onTap: () =>
                              context.push(AppRoutes.toolCuttingStock),
                        ),
                        _tile(
                          context,
                          icon: Icons.warehouse_outlined,
                          title: 'Full inventory',
                          subtitle:
                              'Categories, thresholds, supplier, bin, ledger',
                          onTap: () => context.push(AppRoutes.inventory),
                        ),
                        _tile(
                          context,
                          icon: Icons.polyline_outlined,
                          title: 'Irregular nesting',
                          subtitle:
                              'Polygonal sheets, real outlines, kerf + spacing',
                          onTap: () =>
                              context.push(AppRoutes.toolPolygonNesting),
                        ),
                        _tile(
                          context,
                          icon: Icons.compare_arrows,
                          title: 'Compare plans',
                          subtitle: 'Run two strategies and choose',
                          onTap: () =>
                              context.push(AppRoutes.toolCuttingCompare),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Saved jobs', style: AppTypography.sectionTitle),
                const SizedBox(height: AppSpacing.sm),
                StreamBuilder<List<CutJobRow>>(
                  stream: plans.watchJobs(),
                  builder: (BuildContext context,
                      AsyncSnapshot<List<CutJobRow>> snap) {
                    final List<CutJobRow> jobs = snap.data ?? <CutJobRow>[];
                    if (jobs.isEmpty) {
                      return Card(
                        color: AppColors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Text(
                            'No saved jobs yet — set up a job and save a plan '
                            'to see it here.',
                            style: AppTypography.emptyBody,
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: <Widget>[
                        for (final CutJobRow job in jobs)
                          _jobCard(context, ref, job),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: AppColors.blue600),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTypography.lightCardTitle),
                  Text(subtitle, style: AppTypography.fieldLabel),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink400),
          ],
        ),
      ),
    );
  }

  Widget _jobCard(BuildContext context, WidgetRef ref, CutJobRow job) {
    return Card(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                    job.mode == 'cut1d' ? Icons.vertical_split : Icons.grid_on,
                    size: 16,
                    color: AppColors.blue600),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(job.name, style: AppTypography.lightCardTitle)),
                Text(job.mode == 'cut1d' ? '1D' : '2D',
                    style: AppTypography.statusChip
                        .copyWith(color: AppColors.statusInfoFg)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            StreamBuilder<List<CutPlanRow>>(
              stream: ref.watch(planServiceProvider).watchPlans(job.id),
              builder: (BuildContext context,
                  AsyncSnapshot<List<CutPlanRow>> snap) {
                final List<CutPlanRow> plans = snap.data ?? <CutPlanRow>[];
                if (plans.isEmpty) {
                  return Text('No saved plans yet.',
                      style: AppTypography.fieldLabel);
                }
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final CutPlanRow p in plans.take(6))
                      ActionChip(
                        avatar: Icon(
                          p.status == 'accepted'
                              ? Icons.check_circle
                              : Icons.history,
                          size: 14,
                          color: p.status == 'accepted'
                              ? AppColors.statusSuccessFg
                              : AppColors.ink500,
                        ),
                        label: Text(
                          '${p.name} · ${p.strategy}',
                          style: AppTypography.fieldLabel,
                        ),
                        onPressed: () => _reopen(ref, p),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reopen(WidgetRef ref, CutPlanRow planRow) async {
    final PlanService svc = ref.read(planServiceProvider);
    final SavedPlan? saved = await svc.reopen(planRow.id);
    if (saved == null) return;
    ref.read(cutSessionProvider.notifier).attachSaved(
          input: saved.input,
          outcome: saved.plan,
          strategy: planRow.strategy,
          jobId: planRow.cutJobId,
          planId: planRow.id,
        );
    // Route via the root navigator context held by the widget — using
    // the ref's element context keeps go_router semantics intact.
    final BuildContext context = ref.context;
    if (context.mounted) {
      context.push(AppRoutes.toolCuttingRun);
    }
  }
}
