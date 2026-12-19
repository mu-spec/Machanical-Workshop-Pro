/// Pattern details: entered values, canonical dimensions, fingerprint,
/// approximation and references — read-only evidence for the current design.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/fabrication_editor_controller.dart';
import '../domain/pattern/pattern_dto.dart';
import 'pattern_states.dart';

class PatternDetailsScreen extends ConsumerWidget {
  const PatternDetailsScreen({required this.familyId, super.key});
  final String familyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FabricationEditorState s = ref.watch(fabricationEditorProvider);
    final PatternDesign? design =
        s.familyId == familyId ? s.design : null;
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
        title: Text('Pattern details',
            style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
      ),
      body: design == null
          ? const Center(
              child: EmptyCanvasNote(title: 'No pattern generated yet'),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: <Widget>[
                _Row('Design id', design.designId),
                _Row('Revision', '${design.revision}'),
                _Row('Family', design.familyId),
                _Row('Engine', '${design.engineId} v${design.engineVersion}'),
                _Row('Status', design.validation.status.name),
                _Row('Quantity', '${design.quantity}'),
                _Row(
                  'Thickness',
                  '${(design.thicknessM * 1000).toStringAsFixed(3)} mm',
                ),
                _Row('Material', design.material.grade),
                _Row('Condition', design.material.condition),
                _Row('Material revision', design.material.revision),
                _Row('Density basis', design.material.densityBasis),
                _Row(
                  'Density',
                  '${design.material.densityKgM3.toStringAsFixed(0)} kg/m³',
                ),
                _Row('Input fingerprint', design.inputFingerprint),
                if (!design.approximation.isExact) ...<Widget>[
                  _Row('Pattern basis', design.approximation.method ?? 'Approximate'),
                  if (design.approximation.maxErrorM != null)
                    _Row('Disclosed tolerance',
                        '${design.approximation.maxErrorM! * 1000} mm'),
                ] else
                  const _Row('Pattern basis', 'exact (no approximation)'),
                _Row(
                  'Seam folded in',
                  design.allowances.seamEnabled
                      ? 'yes — ${(design.allowances.seamOverlapM * 1000).toStringAsFixed(2)} mm lap'
                      : 'no',
                ),
                _Row('Kerf applied', 'no (metadata only)'),
                const SizedBox(height: AppSpacing.sm),
                Text('Canonical dimensions',
                    style: AppTypography.fieldSectionLabel),
                const SizedBox(height: AppSpacing.xs),
                for (final MapEntry<String, double> e
                    in design.canonicalDims.entries)
                  _Row(e.key, '${e.value} m'),
                const SizedBox(height: AppSpacing.sm),
                Text('Entered values',
                    style: AppTypography.fieldSectionLabel),
                const SizedBox(height: AppSpacing.xs),
                for (final MapEntry<String, double> e
                    in design.enteredValues.entries)
                  _Row(
                    e.key,
                    '${e.value} ${design.enteredUnits[e.key] ?? ''}',
                  ),
                if (design.notes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Notes', style: AppTypography.fieldSectionLabel),
                  for (final String n in design.notes)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        n,
                        style: AppTypography.projectMeta?.copyWith(
                          color: AppColors.ink600,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Text('References', style: AppTypography.fieldSectionLabel),
                if (design.references.isEmpty)
                  Text(
                    'None recorded for this generation.',
                    style: AppTypography.projectMeta?.copyWith(
                      color: AppColors.ink500,
                    ),
                  ),
                for (final String r in design.references)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      r,
                      style: AppTypography.projectMeta?.copyWith(
                        color: AppColors.ink600,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: LayoutBuilder(builder: (BuildContext context, BoxConstraints c) {
        final Widget labelText = Text(label, style: AppTypography.detailLabel
            ?.copyWith(color: AppColors.ink500));
        final Widget valueText = Text(value, style: AppTypography.detailValue
            ?.copyWith(color: AppColors.navy900));
        if (c.maxWidth < 340 || MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[labelText, valueText]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          SizedBox(width: 150, child: labelText), Expanded(child: valueText),
        ]);
      }),
    );
  }
}
