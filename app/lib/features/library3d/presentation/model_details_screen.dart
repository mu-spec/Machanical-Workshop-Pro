/// m68 — Model details (spec §3.43 / §3.45).
///
/// Identity, verified dimensions with units, the component hierarchy
/// tree, per-component labels, animation/explode/section capability,
/// source + licence + attribution, measurement rules (model
/// coordinates only) and the limitations block. Approximate values are
/// labelled `Approx` vs `Verified` from the manifest's certainty —
/// nothing is shown as verified when it is not.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../features/workshop/export/document_exporter.dart';
import '../domain/glb_loader.dart';
import '../export/model_export_service.dart';
import '../export/glb_exporter.dart' show GlbExportResult;
import '../export/stl_exporter.dart' show StlExportResult;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/model_manifest.dart';
import '../domain/scene_graph.dart';

class ModelDetailsScreen extends StatelessWidget {
  const ModelDetailsScreen({super.key, required this.entry});

  final ModelEntry entry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxl),
          children: <Widget>[
            Row(
              children: <Widget>[
                IconButton(
                  key: const ValueKey<String>('modeldetails.back'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      size: 20, color: AppColors.navy900),
                ),
                Expanded(
                  child: Text('Model details',
                      style: AppTypography.pageTitle),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(entry.name, style: AppTypography.lightCardTitle),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _pill(entry.family, color: AppColors.blue600),
                _pill(_reviewLabel(entry.reviewStatus),
                    color: entry.reviewStatus == 'verified'
                        ? AppColors.statusSuccessFg
                        : AppColors.statusWarningFg),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // ── identity / dimensions ────────────────────────────────
            _section('Identity', <Widget>[
              _row('Model id', entry.id),
              _row('Source', entry.source),
              _row('Geometry revision', entry.geometryRevision),
              _row('Triangles', '${entry.triangleCount}'),
              _row('File size', _formatBytes(entry.byteSize)),
              _row('Scale convention', entry.scaleConvention),
            ]),
            _section('Verified dimensions', <Widget>[
              if (entry.dimensions.isEmpty)
                Text('No verified dimensions recorded for this model.',
                    style: AppTypography.lightCardSubtitle
                        ?.copyWith(color: AppColors.ink500)),
              for (final ModelDimension d in entry.dimensions)
                _row(
                  '${d.label} (${d.unit})',
                  '${_num(d.value)}  '
                  '— ${d.certainty == 'catalogue-verified'
                      ? 'Verified'
                      : d.certainty == 'standard-size'
                          ? 'Standard size'
                          : 'Approx (educational)'}',
                ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Measurement rule: distances are computed in model '
                'coordinates (metres), never screen pixels. Values from '
                'this model are never metrology claims.',
                style: AppTypography.lightCardSubtitle
                    ?.copyWith(color: AppColors.ink500),
              ),
            ]),

            // ── hierarchy ───────────────────────────────────────────
            _section('Component hierarchy', <Widget>[
              Text(entry.components.isEmpty
                  ? 'Flat model — no named components.'
                  : 'Tap a component to highlight it in the viewer.',
                  style: AppTypography.lightCardSubtitle
                      ?.copyWith(color: AppColors.ink500)),
              const SizedBox(height: AppSpacing.xs),
              for (final ModelComponentInfo c in entry.components)
                Padding(
                  padding: EdgeInsets.only(left: _treeIndent(c.parentId)),
                  child: ListTile(
                    key: ValueKey<String>('component.${c.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.circle, size: 7,
                        color: AppColors.blue600),
                    title: Text(c.label, style: AppTypography.lightCardTitle),
                    subtitle: (c.explodeDistanceM ?? 0) > 0
                        ? Text(
                            'Explodes ${((c.explodeDistanceM ?? 0) * 1000).round()} mm',
                            style: AppTypography.lightCardSubtitle
                                ?.copyWith(color: AppColors.ink500))
                        : null,
                  ),
                ),
            ]),

            // ── capability ──────────────────────────────────────────
            _section('Capability', <Widget>[
              _row('Hierarchy', '${entry.components.length} components'),
              _row('Animations',
                  '${entry.animations.length} — educational authored '
                  'motion only (no physics, stress or certification)'),
              _row('Explode',
                  entry.explodeSupported
                      ? 'Deterministic explode (assembly displacement)'
                      : 'Not authored in this file'),
              _row('Section', entry.sectionCapability == 'clip-plane'
                  ? 'Genuine clip-plane section'
                  : 'Not available'),
              for (final ModelAnimationInfo a in entry.animations)
                _row('Clip "${a.name}"', '${a.durationSeconds.toStringAsFixed(1)} s'),
            ]),

            // ── source / licence ────────────────────────────────────
            _section('Source, licence & attribution', <Widget>[
              _row('Source', entry.source),
              _row('Licence', entry.licence),
              if (entry.attribution.isNotEmpty)
                _row('Attribution', entry.attribution),
              if (entry.source == 'original-procedural')
                Text(
                  'Created as original procedural geometry for this app — '
                  'no manufacturer or third-party model is bundled. '
                  'Dimensions are labelled Verified / Standard / Approx '
                  'per family in the model manifest.',
                  style: AppTypography.lightCardSubtitle
                      ?.copyWith(color: AppColors.ink500),
                ),
            ]),

            // ── exports ────────────────────────────────────────────
            _section('Export', <Widget>[
              const Text(
                  'GLB re-serialises this exact file. STL writes the '
                  'genuine mesh in millimetres (not watertightness-'
                  'certified). DXF exports component footprints through '
                  'the Phase 04 exporter. STEP needs a validated CAD '
                  'kernel and stays unavailable rather than faked.',
                  style: AppTypography.lightCardSubtitle),
              const SizedBox(height: AppSpacing.sm),
              _ExportButtons(entry: entry),
            ]),

            // ── limitations ─────────────────────────────────────────
            _section('Limitations', <Widget>[
              Text(
                '• Educational reference geometry — not a substitute for '
                'manufacturer drawings or physical inspection.\n'
                '• Approximate components are labelled as such; do not '
                'machine from these dimensions.\n'
                '• Section slices and exploded views are visual aids.\n'
                '• Animation shows authored assembly order only.\n'
                '• Redistribution of user-imported files stays subject to '
                'their own licence, which the importer must state.',
                style: AppTypography.lightCardSubtitle
                    ?.copyWith(color: AppColors.ink600, height: 1.5),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  static double _treeIndent(String? parentId) => parentId == null ? 0 : 28;

  static String _reviewLabel(String status) => switch (status) {
        'verified' => 'Verified',
        'pending-technical-review' => 'Pending technical review',
        _ => status,
      };

  static String _num(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e6) {
      return v.toStringAsFixed(0);
    }
    return v.toStringAsFixed(v.abs() < 1 ? 3 : 2);
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Widget _pill(String text, {required Color color}) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(text,
            style: AppTypography.statusChip?.copyWith(color: color)),
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 132,
              child: Text(label,
                  style: AppTypography.detailLabel
                      ?.copyWith(color: AppColors.ink500)),
            ),
            Expanded(
              child: Text(value,
                  key: ValueKey<String>('detail.$label'),
                  style: AppTypography.detailValue),
            ),
          ],
        ),
      );

  Widget _section(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.lg),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      );
}

/// Route-level resolver: opens Model details for a manifest id without
/// the caller needing the parsed entry.
class ModelDetailsById extends StatelessWidget {
  const ModelDetailsById({super.key, required this.entryId});

  final String entryId;

  Future<ModelEntry?> _resolve() async {
    final String raw =
        await rootBundle.loadString('assets/models/model_manifest.json');
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      return null;
    }
    final ModelManifest manifest = ModelManifest.fromJson(decoded);
    for (final ModelEntry e in manifest.models) {
      if (e.id == entryId) {
        return e;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ModelEntry?>(
      future: _resolve(),
      builder: (BuildContext context, AsyncSnapshot<ModelEntry?> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final ModelEntry? entry = snap.data;
        if (entry == null) {
          return Scaffold(
            body: Center(
              child: Text('Model "$entryId" is not in the manifest.'),
            ),
          );
        }
        return ModelDetailsScreen(entry: entry);
      },
    );
  }
}

class _ExportButtons extends StatefulWidget {
  const _ExportButtons({required this.entry});

  final ModelEntry entry;

  @override
  State<_ExportButtons> createState() => _ExportButtonsState();
}

class _ExportButtonsState extends State<_ExportButtons> {
  bool _busy = false;

  Future<Uint8List> _sourceBytes() async {
    final String path = widget.entry.path;
    if (widget.entry.source == 'user-imported') {
      final File f = File(path);
      if (!await f.exists()) {
        throw StateError('model file missing on disk: $path');
      }
      return f.readAsBytes();
    }
    final ByteData data = await rootBundle.load(path);
    return Uint8List.sublistView(data);
  }

  Future<void> _run(String kind) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final Uint8List bytes = await _sourceBytes();
      final LoadedGltf gltf = GlbLoader().load(bytes);
      final ModelExportService svc = const ModelExportService();
      switch (kind) {
        case 'glb':
          final GlbExportResult r = svc.toGlb(gltf);
          final DocumentExportOutcome o =
              await const DocumentExporter().saveBytes(
            bytes: r.bytes,
            suggestedName: '${widget.entry.id}.glb',
            dialogTitle: 'Export GLB',
          );
          _outcome(o, 'GLB');
        case 'stl':
          final StlExportResult r = svc.toStl(gltf);
          if (r.report.refused) {
            _notify('STL refused',
                r.report.refusalReason ?? 'integrity check refused export');
            return;
          }
          final DocumentExportOutcome o =
              await const DocumentExporter().saveBytes(
            bytes: r.bytes,
            suggestedName: '${widget.entry.id}.stl',
            dialogTitle:
                'Export STL (millimetres, no watertightness claim)',
          );
          _outcome(o, 'STL');
        case 'dxf':
          final String dxf = svc.toDxf(
              gltf: gltf, entry: widget.entry);
          final DocumentExportOutcome o =
              await const DocumentExporter().saveText(
            text: dxf,
            suggestedName: '${widget.entry.id}-footprints.dxf',
            dialogTitle: 'Export DXF (component footprints)',
          );
          _outcome(o, 'DXF');
        case 'step':
          await showDialog<void>(
            context: context,
            builder: (BuildContext ctx) => AlertDialog(
              key: const ValueKey<String>('modeldetails.step'),
              title: const Text('STEP unavailable'),
              content: const Text(
                  ModelExportService.stepUnavailable),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Understood'),
                ),
              ],
            ),
          );
      }
    } on Object catch (e) {
      _notify('Export failed', e.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _outcome(DocumentExportOutcome o, String kind) {
    _notify(
      switch (o) {
        DocumentExportOutcome.saved => '$kind exported',
        DocumentExportOutcome.cancelled => 'Export cancelled',
        DocumentExportOutcome.failed => 'Export failed',
      },
      o == DocumentExportOutcome.saved
          ? 'Saved through the system dialog — nothing else was '
              'claimed about the destination.'
          : '',
    );
  }

  void _notify(String title, String body) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(body.isEmpty ? title : '$title — $body'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        OutlinedButton.icon(
          key: const ValueKey<String>('modeldetails.exportGlb'),
          onPressed: _busy ? null : () => _run('glb'),
          icon: const Icon(Icons.file_copy_outlined, size: 18),
          label: const Text('GLB'),
        ),
        OutlinedButton.icon(
          key: const ValueKey<String>('modeldetails.exportStl'),
          onPressed: _busy ? null : () => _run('stl'),
          icon: const Icon(Icons.view_in_ar_outlined, size: 18),
          label: const Text('STL'),
        ),
        OutlinedButton.icon(
          key: const ValueKey<String>('modeldetails.exportDxf'),
          onPressed: _busy ? null : () => _run('dxf'),
          icon: const Icon(Icons.crop_free, size: 18),
          label: const Text('DXF'),
        ),
        OutlinedButton.icon(
          key: const ValueKey<String>('modeldetails.exportStep'),
          onPressed: _busy ? null : () => _run('step'),
          icon: const Icon(Icons.science_outlined, size: 18),
          label: const Text('STEP'),
        ),
      ],
    );
  }
}
