/// m41 — the shared fabrication editor: one shell for all eight families.
///
/// Structure (approved navigation): header → family dimensions → thickness /
/// quantity / material → Generate → pattern surface (or its honest state) →
/// step chips to 2D, 3D, details, allowances (sheet), BOM and export.
/// Undo/redo act on committed input snapshots only; the live pattern is
/// regenerated from the current form and marked stale when the form is
/// invalid, so the canvas can never be mistaken for the fields above it.
library;

// ignore: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../data/repositories/fabrication_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_sheet.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../tools/domain/materials/material_library.dart';
import '../application/fabrication_editor_controller.dart';
import '../domain/families/family_spec.dart';
import '../domain/pattern/pattern_dto.dart';
import 'allowances_sheet.dart';
import 'pattern_canvas_2d.dart';
import 'pattern_states.dart';

class FabricationEditorScreen extends ConsumerStatefulWidget {
  const FabricationEditorScreen({required this.familyId, super.key});
  final String familyId;

  @override
  ConsumerState<FabricationEditorScreen> createState() =>
      _FabricationEditorScreenState();
}

class _FabricationEditorScreenState
    extends ConsumerState<FabricationEditorScreen> {
  bool _queryDesignHandled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(fabricationEditorProvider);
      final FabricationEditorController c =
          ref.read(fabricationEditorProvider.notifier);
      if (state.familyId != widget.familyId) {
        c.selectFamily(widget.familyId);
      }
      // Reopen: `?design=<id>` restores the stored inputs + stored
      // pattern verbatim (historical geometry, never regenerated).
      final String? designId =
          GoRouter.of(context).state.uri.queryParameters['design'];
      if (!_queryDesignHandled && designId != null && designId.isNotEmpty) {
        _queryDesignHandled = true;
        _reopen(designId);
      } else if (designId == null || designId.isEmpty) {
        _queryDesignHandled = true;
      }
    });
  }

  Future<void> _reopen(String designId) async {
    final SavedFabricationDesign? d =
        await ref.read(fabricationRepositoryProvider).byId(designId);
    if (d == null || !mounted) return;
    ref.read(fabricationEditorProvider.notifier).loadDesign(
          designId: d.id,
          revision: d.revision,
          inputsJson: d.inputsJson,
          patternJson: d.patternJson,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Opened "${d.name}" — revision ${d.revision}.')));
    }
  }

  Future<void> _saveDesign(
      FabricationEditorController c, FabricationEditorState s) async {
    final PatternDesign? design = s.design;
    if (design == null) return;
    final TextEditingController nameCtl = TextEditingController(
      text: c.loadedDesignId == null
          ? '${specTitle(s.familyId)} pattern'
          : '${specTitle(s.familyId)} pattern',
    );
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Save design'),
        content: TextField(
          controller: nameCtl,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Design name'),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(nameCtl.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final FabricationRepository repo =
          ref.read(fabricationRepositoryProvider);
      final String inputsJson = jsonEncode(<String, Object?>{
        'rawText': s.rawText,
        'thicknessText': s.thicknessText,
        'quantityText': s.quantityText,
        'unitSystem': s.unitSystem,
        'allowances': s.allowances.toJson(),
        'materialId': s.materialId,
        'userDensity': s.userDensity,
        'seamFieldText': s.seamFieldText,
      });
      final String patternJson = jsonEncode(design.toJson());
      final double thicknessM =
          (double.tryParse(s.thicknessText.trim()) ?? 0) / 1000.0;
      final int quantity =
          int.tryParse(s.quantityText.trim()) ?? 1;
      final SavedFabricationDesign? existing = c.loadedDesignId == null
          ? null
          : await repo.byId(c.loadedDesignId!);
      final bool isUpdate = existing != null;
      final DateTime now = DateTime.now();
      final SavedFabricationDesign row = SavedFabricationDesign(
        id: existing?.id ?? _newDesignId(),
        projectId: existing?.projectId,
        name: name,
        familyId: s.familyId,
        engineId: s.familyId,
        engineVersion: 1,
        revision: (existing?.revision ?? 0) + 1,
        status: design.validation.status.name,
        quantity: quantity,
        thicknessM: thicknessM,
        inputsJson: inputsJson,
        patternJson: patternJson,
        fingerprint: design.inputFingerprint,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await repo.save(row);
      c.loadedDesignId = row.id;
      c.loadedRevision = row.revision;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(isUpdate
                ? 'Saved revision ${row.revision}.'
                : 'Design saved.')));
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _newDesignId() {
    final DateTime now = DateTime.now();
    return 'd-${now.microsecondsSinceEpoch}-${now.millisecondsSinceEpoch % 9973}';
  }

  String specTitle(String familyId) {
    final FamilySpec? sp = familySpecById(familyId);
    return sp?.title ?? 'Pattern';
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.toolFabrication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FabricationEditorState s = ref.watch(fabricationEditorProvider);
    final FabricationEditorController c =
        ref.read(fabricationEditorProvider.notifier);
    final FamilySpec? spec = s.spec;
    if (spec == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Unknown family')),
        body: const Center(child: Text('This family does not exist.')),
      );
    }
    final GenerationOutcome? outcome = s.outcome;
    final PatternDesign? design = s.design;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('editor-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to families',
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('undo'),
            tooltip: 'Undo input change',
            onPressed: s.canUndo ? c.undo : null,
            icon: const Icon(Icons.undo_rounded),
            color: AppColors.navy900,
          ),
          IconButton(
            key: const Key('redo'),
            tooltip: 'Redo input change',
            onPressed: s.canRedo ? c.redo : null,
            icon: const Icon(Icons.redo_rounded),
            color: AppColors.navy900,
          ),
          IconButton(
            key: const Key('allowances'),
            tooltip: 'Allowances',
            onPressed: () => _openAllowances(c, s),
            icon: const Icon(Icons.tune_rounded),
            color: AppColors.navy900,
          ),
          IconButton(
            key: const Key('save-design'),
            tooltip: 'Save design',
            onPressed: _busy || s.design == null
                ? null
                : () => _saveDesign(c, s),
            icon: const Icon(Icons.save_outlined),
            color: AppColors.navy900,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: <Widget>[
            Text(spec.title, style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900)),
            const SizedBox(height: AppSpacing.sm),
            Text(spec.blurb,
                style: AppTypography.pageSubtitle
                    ?.copyWith(color: AppColors.ink600)),
            for (final String note in spec.notes) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                note,
                style: AppTypography.projectMeta
                    ?.copyWith(color: const Color(0xFF8A5200)),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            _SectionLabel('Dimensions'),
            const SizedBox(height: AppSpacing.sm),
            for (final FamilyFieldSpec f in spec.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextFormField(
                        key: Key('field-${f.id}'),
                        initialValue: s.rawText[f.id] ?? '',
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: '${f.label} (${f.unit})',
                          helperText: f.help,
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (String text) => c.setField(f.id, text),
                      ),
                    ),
                  ],
                ),
              ),
            if (spec.familyId == 'cylinder')
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TextFormField(
                  key: const Key('field-seamAllowance'),
                  initialValue: s.seamFieldText,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText:
                        'Seam allowance (${s.unitSystem == "in" ? "in" : "mm"}) — '
                        'added once',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: c.setSeamField,
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            _SectionLabel('Stock'),
            const SizedBox(height: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                    key: const Key('field-thickness'),
                    initialValue: s.thicknessText,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText:
                          'Thickness (${s.unitSystem == "in" ? "in" : "mm"})',
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: c.setThickness,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                    key: const Key('field-quantity'),
                    initialValue: s.quantityText,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quantity (pcs)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: c.setQuantity,
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<String>(
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(value: 'mm', label: Text('mm')),
                    ButtonSegment<String>(value: 'in', label: Text('in')),
                  ],
                  selected: <String>{s.unitSystem},
                  onSelectionChanged: (Set<String> v) =>
                      c.setUnitSystem(v.first),
                  showSelectedIcon: false,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              itemHeight: null,
              isDense: false,
              key: const Key('material-select'),
              isExpanded: true,
              value: s.materialId,
              decoration: const InputDecoration(
                labelText: 'Material',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: <DropdownMenuItem<String>>[
                for (final MaterialRecord r in kMaterialLibrary)
                  DropdownMenuItem<String>(
                    value: r.id,
                    child: Text('${r.designation} · ${r.condition}'),
                  ),
                const DropdownMenuItem<String>(
                  value: '__user_density__',
                  child: Text('User-entered density…'),
                ),
              ],
              onChanged: (String? v) {
                if (v == null) return;
                if (v == '__user_density__') {
                  c.setMaterial(s.materialId, userDensity: s.userDensity ?? 7850);
                } else {
                  c.setMaterial(v);
                }
              },
            ),
            for (final MaterialRecord r in kMaterialLibrary)
              if (r.id == s.materialId)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text('${r.designation} · ${r.condition}', style: AppTypography.fieldLabel),
                ),
            if (s.userDensity != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const Key('field-density'),
                initialValue: (s.userDensity ?? 0).toStringAsFixed(0),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Density (kg/m³) — user-entered, recorded as typed',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (String text) {
                  final double d = double.tryParse(text.trim()) ?? 0;
                  c.setMaterial(s.materialId, userDensity: d > 0 ? d : null);
                },
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    key: const Key('generate'),
                    onPressed: c.generate,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      'Generate',
                      style: AppTypography.actionLabel?.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            // ── pattern surface + honest states ────────────────────────
            if (s.stale && design != null) ...<Widget>[
              const StaleBanner(),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (outcome != null &&
                outcome.design == null &&
                outcome.refusalReason != null) ...<Widget>[
              RefusalBanner(outcome: outcome),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (outcome != null &&
                outcome.refusalReason == null &&
                outcome.issues.isNotEmpty) ...<Widget>[
              IssueBanner(issues: outcome.issues),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (design != null &&
                design.validation.status == PatternStatus.nonDevelopable) ...<Widget>[
              NonDevelopableBanner(outcome: outcome!),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (design != null &&
                design.validation.status == PatternStatus.valid)
              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    SizedBox(height: 240, child: PatternCanvas2D(design: design)),
                    const PatternCanvasFooter(),
                  ],
                ),
              )
            else if (design == null &&
                (outcome == null ||
                    (outcome.refusalReason == null &&
                        outcome.issues.isEmpty))) ...<Widget>[
              Container(
                constraints: const BoxConstraints(minHeight: 220),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: const EmptyCanvasNote(),
              ),
            ],
            if (design != null &&
                design.validation.status == PatternStatus.valid &&
                !design.canEnterManufacturing) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              const Text('Analytical pattern only: enter a positive material '
                  'thickness before manufacturing or export.'),
            ],
            const SizedBox(height: AppSpacing.md),
            _SectionLabel('Next steps'),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                _StepChip(
                  label: 'Preview 2D',
                  icon: Icons.pan_tool_alt_rounded,
                  enabled: design != null &&
                      design.validation.status == PatternStatus.valid,
                  onTap: () => context.push(
                    AppRoutes.fabricationPreview(widget.familyId),
                  ),
                ),
                _StepChip(
                  label: '3D view',
                  icon: Icons.view_in_ar_rounded,
                  enabled: design != null,
                  onTap: () => context.push(
                    AppRoutes.fabricationPreview3d(widget.familyId),
                  ),
                ),
                _StepChip(
                  label: 'Pattern details',
                  icon: Icons.info_outline_rounded,
                  enabled: design != null,
                  onTap: () => context.push(
                    AppRoutes.fabricationDetails(widget.familyId),
                  ),
                ),
                _StepChip(
                  label: 'Allowances',
                  icon: Icons.tune_rounded,
                  enabled: true,
                  onTap: () => _openAllowances(c, s),
                ),
                _StepChip(
                  label: 'Bill of materials',
                  icon: Icons.list_alt_rounded,
                  enabled: design != null &&
                      design.validation.status == PatternStatus.valid,
                  onTap: () => context.push(
                    AppRoutes.fabricationBom(widget.familyId),
                  ),
                ),
                _StepChip(
                  label: 'Export',
                  icon: Icons.ios_share_rounded,
                  enabled: design != null &&
                      design.canEnterManufacturing &&
                      !s.stale,
                  onTap: () => context.push(
                    AppRoutes.fabricationExport(widget.familyId),
                  ),
                ),
                _StepChip(
                  label: 'Drawing',
                  icon: Icons.draw_rounded,
                  enabled: design != null &&
                      design.validation.status == PatternStatus.valid,
                  onTap: () => context.push(
                    AppRoutes.fabricationDrawing(widget.familyId),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openAllowances(
    FabricationEditorController c,
    FabricationEditorState s,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvas,
      useSafeArea: true,
      builder: (BuildContext ctx) => ResponsiveSheet(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.lg),
        child: AllowancesSheet(
          familyId: s.familyId,
          allowances: s.allowances,
          onChanged: c.setAllowances,
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTypography.fieldSectionLabel);
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('step-$label'),
      borderRadius: BorderRadius.circular(20),
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: enabled ? AppColors.white : AppColors.surface100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: enabled ? AppColors.borderStrong : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon,
                size: 16,
                color: enabled ? AppColors.navy900 : AppColors.ink400),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.projectMeta?.copyWith(
                color: enabled ? AppColors.navy900 : AppColors.ink400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
