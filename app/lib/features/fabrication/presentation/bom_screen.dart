/// m45 — bill of materials for the current design: net areas from the same
/// pattern DTO as the exports, theoretical mass, allowances summary and
/// honest scope statements. The cutting-optimizer action is present but
/// disabled with an explicit Phase 05 notice.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/bom_builder.dart';
import '../application/fabrication_editor_controller.dart';
import '../domain/pattern/pattern_dto.dart';
import 'pattern_states.dart';

class BomScreen extends ConsumerWidget {
  const BomScreen({required this.familyId, super.key});
  final String familyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FabricationEditorState s = ref.watch(fabricationEditorProvider);
    final PatternDesign? design =
        s.familyId == familyId && !s.stale ? s.design : null;
    final BomTable? bom = design == null ? null : buildBom(design);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to editor',
          onPressed: () => context.pop(),
        ),
        title: Text('Bill of materials',
            style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
      ),
      body: bom == null
          ? const Center(
              child: EmptyCanvasNote(
                title: 'No current pattern to price up',
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: <Widget>[
                if (s.stale)
                  const Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.sm),
                    child: StaleBanner(),
                  ),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: _box(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('${bom.grade} · ${bom.materialId}',
                          style: AppTypography.cardHeading),
                      const SizedBox(height: 4),
                      Text(
                        'Revision ${bom.materialRevision} · density basis '
                        '${bom.densityBasis} · '
                        '${bom.densityKgM3.toStringAsFixed(0)} kg/m³ · '
                        't = ${(bom.thicknessM * 1000).toStringAsFixed(2)} mm '
                        '· qty ${bom.quantity}',
                        style: AppTypography.projectMeta
                            ?.copyWith(color: AppColors.ink500),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final String n in bom.notes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• $n',
                            style: AppTypography.projectMeta?.copyWith(
                              color: AppColors.ink600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: _box(),
                  child: Column(
                    children: <Widget>[
                      for (final BomRow r in bom.rows)
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${r.index}. ${r.label}',
                                  style: AppTypography.fieldLabel,
                                ),
                              ),
                              Text(
                                '${(r.netAreaM2 * 1e4).toStringAsFixed(1)} cm²'
                                ' · ${r.massKg.toStringAsFixed(3)} kg',
                                style: AppTypography.fieldValue,
                              ),
                            ],
                          ),
                        ),
                      const Divider(),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text('Total net area',
                                style: AppTypography.fieldLabel),
                          ),
                          Text(
                            '${(bom.totalNetAreaM2 * 1e4).toStringAsFixed(1)} cm²',
                            style: AppTypography.fieldValue,
                          ),
                        ],
                      ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text('Total volume',
                                style: AppTypography.fieldLabel),
                          ),
                          Text(
                            '${(bom.totalVolumeM3 * 1e6).toStringAsFixed(1)} cm³',
                            style: AppTypography.fieldValue,
                          ),
                        ],
                      ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text('Theoretical mass',
                                style: AppTypography.fieldLabel),
                          ),
                          Text(
                            '${bom.totalMassKg.toStringAsFixed(3)} kg',
                            style: AppTypography.fieldValue,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: _box(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Allowances in effect',
                          style: AppTypography.cardHeading),
                      const SizedBox(height: 6),
                      for (final String a in bom.allowanceSummary)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• $a',
                            style: AppTypography.projectMeta?.copyWith(
                              color: AppColors.ink600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  key: const Key('optimize-cuts-disabled'),
                  onPressed: null,
                  icon: const Icon(Icons.content_cut_rounded),
                  label: const Text('Optimize cuts'),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cutting optimization ships in Phase 05 — this action stays '
                  'disabled until then, rather than implying stock nesting '
                  'that does not exist.',
                  style: AppTypography.projectMeta?.copyWith(
                    color: AppColors.ink500,
                  ),
                ),
              ],
            ),
    );
  }

  BoxDecoration _box() => BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      );
}
