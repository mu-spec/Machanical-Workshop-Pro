/// mfamily-drawing — the dimensioned pattern preview: the contours plus
/// the dimension annotations the engine recorded, with the entered
/// dimensions echoed as a table. Schematic — the PDF export is the
/// scale-verified artifact.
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
import 'pattern_canvas_2d.dart';
import 'pattern_states.dart';

class FamilyDrawingScreen extends ConsumerWidget {
  const FamilyDrawingScreen({required this.familyId, super.key});
  final String familyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FabricationEditorState s = ref.watch(fabricationEditorProvider);
    final PatternDesign? design =
        s.familyId == familyId && !s.stale ? s.design : null;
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
        title: Text('Drawing',
            style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
      ),
      body: design == null
          ? const Center(
              child: EmptyCanvasNote(title: 'No current pattern to draw'),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: <Widget>[
                Container(
                  height: 340,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      Expanded(child: PatternCanvas2D(design: design)),
                      const PatternCanvasFooter(),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('Dimensions on this drawing',
                    style: AppTypography.fieldSectionLabel),
                const SizedBox(height: AppSpacing.xs),
                for (final PatternPiece p in design.pieces)
                  for (final DimensionAnnotation d in p.dimensions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${d.kind} — ${p.label}',
                              style: AppTypography.fieldLabel,
                            ),
                          ),
                          Text(d.text, style: AppTypography.fieldValue),
                        ],
                      ),
                    ),
                if (design.pieces
                    .expand((PatternPiece p) => p.dimensions)
                    .isEmpty)
                  Text(
                    'The engine recorded no dimension annotations for this '
                    'family — the entered values below are the authority.',
                    style: AppTypography.projectMeta
                        ?.copyWith(color: AppColors.ink500),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text('Entered dimensions',
                    style: AppTypography.fieldSectionLabel),
                const SizedBox(height: AppSpacing.xs),
                for (final MapEntry<String, double> e
                    in design.enteredValues.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Text(e.key, style: AppTypography.fieldLabel)),
                        Text(
                          '${e.value} ${design.enteredUnits[e.key] ?? ''}',
                          style: AppTypography.fieldValue,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Schematic view. For a scale-verified sheet use Export → '
                  'PDF (100 mm calibration ruler on every page).',
                  style: AppTypography.projectMeta
                      ?.copyWith(color: AppColors.ink500),
                ),
              ],
            ),
    );
  }
}
