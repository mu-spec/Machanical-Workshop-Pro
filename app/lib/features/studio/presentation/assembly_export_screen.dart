/// massembly-export — Assembly export & BOM (Phase 09 §8).
///
/// Exports the CURRENT editor session (live controller state): versioned
/// project JSON, dimensioned diagram PDF, BOM PDF/CSV, component list
/// CSV, motion summary CSV. Each row previews its actual content before
/// saving through the shared secure file exporter. Honest limitations
/// are stated on screen: educational diagram (not a manufacturing
/// drawing), no STEP (no validated CAD B-rep engine), ideal-kinematics
/// disclosures.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../features/workshop/export/document_exporter.dart';
import '../../../features/workshop/export/text_pdf.dart';
import '../application/studio_controller.dart';
import '../application/studio_providers.dart';
import '../domain/assembly_dto.dart';
import '../domain/bom.dart';
import '../domain/kinematics_engine.dart';
import '../domain/studio_types.dart';
import '../export/assembly_bom_pdf.dart';
import '../export/assembly_csvs.dart';
import '../export/assembly_diagram_pdf.dart';
import '../export/assembly_project_json.dart';

class AssemblyExportScreen extends ConsumerStatefulWidget {
  const AssemblyExportScreen({super.key});

  @override
  ConsumerState<AssemblyExportScreen> createState() =>
      _AssemblyExportScreenState();
}

class _AssemblyExportScreenState extends ConsumerState<AssemblyExportScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export({
    required String label,
    required Future<DocumentExportOutcome> Function() run,
  }) =>
      _run(() async {
        final DocumentExportOutcome outcome = await run();
        switch (outcome) {
          case DocumentExportOutcome.saved:
            _notify('$label saved.');
          case DocumentExportOutcome.cancelled:
            _notify('Save cancelled — nothing was written.');
          case DocumentExportOutcome.failed:
            _notify('$label could not be saved.');
        }
      });

  @override
  Widget build(BuildContext context) {
    final StudioController c = ref.watch(studioControllerProvider);
    final MechanicalAssembly assembly = c.assembly;
    final String base = _safeBase(assembly.name);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(c),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, AppSpacing.xs, AppSpacing.gutter,
                    AppSpacing.xl),
                children: <Widget>[
                  _notice(
                    icon: Icons.info_outline_rounded,
                    color: AppColors.statusInfoFg,
                    text:
                        'Exports describe the CURRENT editor state. The '
                        'diagram is an educational assembly diagram — not a '
                        'manufacturing drawing (no tolerances, fits or GD&T). '
                        'STEP is unavailable: this release has no validated '
                        'CAD B-rep engine.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _row(
                    title: 'Project file (JSON)',
                    subtitle:
                        'Versioned envelope · assembly round-trips exactly · '
                        '${assembly.components.length} component(s)',
                    preview: () {
                      final String text = encodeAssemblyProject(assembly);
                      return text.length > 1600
                          ? '${text.substring(0, 1600)}\n… (truncated)'
                          : text;
                    },
                    save: () => _export(
                      label: 'Project file',
                      run: () => const DocumentExporter().saveText(
                        text: encodeAssemblyProject(assembly),
                        suggestedName: '$base-project.json',
                        dialogTitle: 'Save assembly project file',
                      ),
                    ),
                  ),
                  _row(
                    title: 'Assembly diagram (PDF)',
                    subtitle:
                        'Dimensioned educational diagram of the initial pose · '
                        'millimetres',
                    preview: () {
                      final Uint8List bytes =
                          buildAssemblyDiagramPdf(assembly);
                      return 'PDF · ${bytes.length} bytes\n\n'
                          '${_diagramOutline(assembly)}';
                    },
                    save: () => _export(
                      label: 'Assembly diagram',
                      run: () => const DocumentExporter().saveBytes(
                        bytes: buildAssemblyDiagramPdf(assembly),
                        suggestedName: '$base-diagram.pdf',
                        dialogTitle: 'Save assembly diagram',
                      ),
                    ),
                  ),
                  _row(
                    title: 'BOM (PDF)',
                    subtitle: 'Grouped quantities with dimensions and refs',
                    preview: () {
                      final Uint8List bytes = buildAssemblyBomPdf(assembly);
                      return 'PDF · ${bytes.length} bytes\n\n'
                          '${_bomOutline(assembly)}';
                    },
                    save: () => _export(
                      label: 'BOM PDF',
                      run: () => const DocumentExporter().saveBytes(
                        bytes: buildAssemblyBomPdf(assembly),
                        suggestedName: '$base-bom.pdf',
                        dialogTitle: 'Save bill of materials',
                      ),
                    ),
                  ),
                  _row(
                    title: 'BOM (CSV)',
                    subtitle: 'Spreadsheet-ready · RFC 4180 · formula-guarded',
                    preview: () => bomCsv(assembly),
                    save: () => _export(
                      label: 'BOM CSV',
                      run: () => const DocumentExporter().saveText(
                        text: bomCsv(assembly),
                        suggestedName: '$base-bom.csv',
                        dialogTitle: 'Save BOM CSV',
                      ),
                    ),
                  ),
                  _row(
                    title: 'Component list (CSV)',
                    subtitle: 'One row per component · identity, pose, dims',
                    preview: () => componentListCsv(assembly),
                    save: () => _export(
                      label: 'Component list',
                      run: () => const DocumentExporter().saveText(
                        text: componentListCsv(assembly),
                        suggestedName: '$base-components.csv',
                        dialogTitle: 'Save component list',
                      ),
                    ),
                  ),
                  _row(
                    title: 'Motion summary (CSV)',
                    subtitle:
                        'Sampled from the engine · input/output speeds · '
                        'ideal-kinematics disclosure',
                    preview: () {
                      final KinematicsModel model = c.kinematics;
                      return motionSummaryCsv(
                        assembly: assembly,
                        model: model,
                      );
                    },
                    save: () => _export(
                      label: 'Motion summary',
                      run: () => const DocumentExporter().saveText(
                        text: motionSummaryCsv(
                            assembly: assembly, model: c.kinematics),
                        suggestedName: '$base-motion.csv',
                        dialogTitle: 'Save motion summary',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _notice(
                    icon: Icons.science_outlined,
                    color: AppColors.statusWarningFg,
                    text:
                        'Motion values are ideal, no-slip, friction-free '
                        'kinematics. No forces, torques, stresses, fatigue or '
                        'efficiency are computed anywhere in this release.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _safeBase(String name) {
    final StringBuffer b = StringBuffer();
    for (final String ch in name.split('')) {
      final bool ok = (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) ||
          (ch.codeUnitAt(0) >= 65 && ch.codeUnitAt(0) <= 90) ||
          (ch.codeUnitAt(0) >= 97 && ch.codeUnitAt(0) <= 122) ||
          ch == '-' ||
          ch == '_';
      if (ok) b.write(ch);
      else if (b.isNotEmpty && !b.toString().endsWith('-')) b.write('-');
    }
    final String s = b.toString().replaceAll(RegExp(r'-+'), '-');
    return s.isEmpty ? 'assembly' : s;
  }

  String _diagramOutline(MechanicalAssembly assembly) {
    final StringBuffer b = StringBuffer('Contents:\n');
    b.write('· Title + educational disclosure\n');
    b.write('· Dimensioned drawing of the initial pose (mm)\n');
    if (assembly.components.isNotEmpty) {
      for (final StudioComponent comp in assembly.components) {
        b.write('· ${comp.name}\n');
      }
    }
    return b.toString();
  }

  String _bomOutline(MechanicalAssembly assembly) {
    final StringBuffer b = StringBuffer('Contents:\n');
    for (final BomRow row in buildBom(assembly)) {
      b.write('· QTY ${row.quantity} × ${row.description}\n');
    }
    if (b.length < 30) b.write('· (no components)\n');
    return b.toString();
  }

  Widget _header(StudioController c) {
    return Container(
      height: AppSizes.settingsHeaderHeight,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.smm),
      child: Row(
        children: <Widget>[
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => context.pop(),
              borderRadius: BorderRadius.circular(AppRadius.thumbWell),
              child: const SizedBox(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                child: Icon(Icons.arrow_back_rounded,
                    size: 24, color: AppColors.navy900),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Assembly export', style: AppTypography.pageTitle),
                Text(c.assembly.name,
                    style: AppTypography.pageSubtitle.copyWith(fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(
      {required IconData icon, required Color color, required String text}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.smm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 11.5, height: 1.4, color: AppColors.ink600)),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required String title,
    required String subtitle,
    required String Function() preview,
    required VoidCallback save,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.smm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title,
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy900)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.ink500)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              FilledButton(
                onPressed: _busy ? null : save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue600,
                  minimumSize: const Size(72, AppSizes.actionHeight),
                ),
                child: const Text('Save'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton.icon(
            onPressed: () {
              final String text = preview();
              showDialog<void>(
                context: context,
                builder: (BuildContext ctx) => AlertDialog(
                  title: Text('Preview — $title'),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: SelectableText(
                        text,
                        style: const TextStyle(
                            fontSize: 11.5, fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                  actions: <Widget>[
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close')),
                  ],
                ),
              );
            },
            icon: const Icon(Icons.visibility_outlined, size: 16),
            label: const Text('Preview export'),
          ),
        ],
      ),
    );
  }
}
