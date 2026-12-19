/// m42 — full-screen pattern preview (2D), pan / zoom / fit.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/fabrication_editor_controller.dart';
import '../domain/families/family_spec.dart';
import '../domain/pattern/pattern_dto.dart';
import 'pattern_canvas_2d.dart';
import 'pattern_states.dart';

class PatternPreviewScreen extends ConsumerWidget {
  const PatternPreviewScreen({required this.familyId, super.key});
  final String familyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PatternDesign? design = _currentDesign(ref, familyId);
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
        title: Text('Pattern preview',
            style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
      ),
      body: Column(
        children: <Widget>[
          if (design == null)
            const Expanded(
              child: EmptyCanvasNote(
                  title: 'No valid pattern for the current inputs'),
            )
          else ...<Widget>[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: PatternCanvas2D(design: design),
              ),
            ),
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
                child: const SingleChildScrollView(child: PatternCanvasFooter()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared reader: the editor controller holds the current design.
PatternDesign? _currentDesign(WidgetRef ref, String familyId) {
  final s = ref.watch(fabricationEditorProvider);
  if (s.familyId != familyId) return null;
  final design = s.design;
  if (design == null) return null;
  if (design.validation.status != PatternStatus.valid) return null;
  return design;
}

/// Route helper so sibling screens can share the same lookup.
FamilySpec? specFor(WidgetRef ref, String familyId) {
  final s = ref.watch(fabricationEditorProvider);
  return s.familyId == familyId ? s.spec : null;
}
