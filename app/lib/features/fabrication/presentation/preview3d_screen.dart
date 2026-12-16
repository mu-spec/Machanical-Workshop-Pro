/// m43 — 3D preview route: orbit over the engine's mesh for the current
/// editor state.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../application/fabrication_editor_controller.dart';
import '../domain/families/family_spec.dart';
import '../domain/geometry/vec.dart';
import '../domain/pattern/pattern_dto.dart';
import 'viewport_3d.dart';

class Preview3dScreen extends ConsumerWidget {
  const Preview3dScreen({required this.familyId, super.key});
  final String familyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FabricationEditorState s = ref.watch(fabricationEditorProvider);
    final PatternDesign? design =
        s.familyId == familyId ? s.design : null;
    final List<Vec3> mesh = design == null
        ? const <Vec3>[]
        : (s.spec?.engine.buildMesh(design) ?? const <Vec3>[]);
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
        title: Text('3D view',
            style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Viewport3D(mesh: mesh, design: design),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                design == null
                    ? 'No model for the current form — the editor will show '
                        'why once the inputs are valid.'
                    : 'Model from ${s.spec?.engine.engineId ?? "engine"} '
                        'v${s.spec?.engine.engineVersion ?? 0} — the same '
                        'geometry the pattern derives from. Reference view '
                        'only; the pattern is the cut authority.',
                style: AppTypography.projectMeta
                    ?.copyWith(color: AppColors.ink500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
