/// m46 — export: DXF (millimetres, layers) and vector PDF (print ruler,
/// tiling). Export is blocked while the form is invalid or the shown
/// pattern is stale; saving goes through the platform save-file picker.
/// Share-sheet export is omitted in this build — stated, not faked.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/export_service.dart';
import '../application/fabrication_editor_controller.dart';
import '../domain/pattern/pattern_dto.dart';
import 'pattern_states.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({required this.familyId, super.key});
  final String familyId;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  String? _status;
  bool _busy = false;

  PatternDesign? get _design {
    final s = ref.watch(fabricationEditorProvider);
    if (s.familyId != widget.familyId || s.stale) return null;
    final design = s.design;
    if (design == null ||
        design.validation.status != PatternStatus.valid ||
        !design.canEnterManufacturing) {
      return null;
    }
    return design;
  }

  Future<void> _run(Future<ExportResult> Function() action) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    final ExportResult r = await action();
    if (mounted) {
      setState(() {
        _busy = false;
        _status = r.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final FabricationEditorState s = ref.watch(fabricationEditorProvider);
    final PatternDesign? design = _design;
    final bool stale = s.familyId == widget.familyId && s.stale;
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
        title: Text('Export',
            style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: <Widget>[
          if (stale && s.design != null) ...<Widget>[
            const StaleBanner(),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (design == null)
            const EmptyCanvasNote(
              title: 'Nothing exportable right now',
            )
          else ...<Widget>[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'This design is valid, complete and current — export is '
                    'enabled.',
                    style: AppTypography.cardSubtitle
                        ?.copyWith(color: AppColors.ink700),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton.icon(
                    key: const Key('export-dxf'),
                    onPressed: _busy ? null : () => _run(() => exportDxf(design)),
                    icon: const Icon(Icons.polyline_rounded),
                    label: const Text('Save DXF (mm, layered)'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton.icon(
                    key: const Key('export-pdf'),
                    onPressed: _busy ? null : () => _run(() => exportPdf(design)),
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: const Text('Save PDF (vector, print ruler)'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                    ),
                  ),
                  if (_status != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _status!,
                      style: AppTypography.projectMeta
                          ?.copyWith(color: AppColors.ink600),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('What these files contain',
                    style: AppTypography.cardHeading),
                const SizedBox(height: 6),
                Text(
                  '• DXF: ASCII AutoCAD 2000 structure, millimetre units, '
                  'layers CUT / SEAM / CONSTRUCTION / DIMENSIONS; full '
                  'circles as CIRCLE entities, straight runs as closed '
                  'polylines — no raster and no pixel coordinates.\n'
                  '• PDF: vector outlines at an explicit scale with a '
                  '100 mm calibration ruler on every page; patterns too '
                  'large for one page are tiled with a 10 mm overlap and '
                  'labelled by tile.\n'
                  '• Share-sheet export is omitted in this build.',
                  style: AppTypography.projectMeta
                      ?.copyWith(color: AppColors.ink600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
