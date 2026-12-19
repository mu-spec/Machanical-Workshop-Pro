/// m72 — component properties sheet (Phase 09 §3, §14).
///
/// Full-height bottom sheet over the canvas: identity, pose (numeric
/// fields + nudge buttons — accessible alternatives to dragging),
/// kind-specific dimensions with units and expected-vs-actual
/// validation messages, provenance (verified material from the Phase 02
/// library; verified catalogue references from Phase 08's catalogue),
/// constraint inspection/edit/removal, and explicit connect flow
/// (component · port · port · kind — no constraint is ever inferred
/// silently).
///
/// Every field change commits through the controller: one bounded
/// undo entry per commit, geometry never silently changed on failure.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/providers/app_providers.dart';
import '../../../data/database/app_database.dart';
import '../application/studio_controller.dart';
import '../application/studio_providers.dart';
import '../domain/assembly_dto.dart';
import '../domain/component_geometry.dart';
import '../domain/constraints.dart';
import '../domain/studio_types.dart';
import 'catalogue_picker.dart';
import 'sheet_labels.dart';

Future<void> showPropertiesSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (BuildContext ctx) =>
        const _PropertiesSheet(key: ValueKey<String>('properties-sheet')),
  );
}

class _PropertiesSheet extends ConsumerStatefulWidget {
  const _PropertiesSheet({super.key});

  @override
  ConsumerState<_PropertiesSheet> createState() => _PropertiesSheetState();
}

class _PropertiesSheetState extends ConsumerState<_PropertiesSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _x = TextEditingController();
  final TextEditingController _y = TextEditingController();
  final TextEditingController _rot = TextEditingController();
  final Map<StudioDimension, TextEditingController> _dims =
      <StudioDimension, TextEditingController>{};

  StudioComponent? _shown;

  @override
  void dispose() {
    _name.dispose();
    _x.dispose();
    _y.dispose();
    _rot.dispose();
    for (final TextEditingController c in _dims.values) {
      c.dispose();
    }
    super.dispose();
  }

  StudioController get _c => ref.read(studioControllerProvider);

  void _sync(StudioComponent c) {
    if (identical(_shown, c)) return;
    _shown = c;
    _name.text = c.name;
    _x.text = _mm(c.xM);
    _y.text = _mm(c.yM);
    _rot.text = (c.rotationRad * 180 / 3.141592653589793).toStringAsFixed(1);
    for (final TextEditingController t in _dims.values) {
      t.dispose();
    }
    _dims.clear();
    for (final StudioDimension d in dimensionsFor(c)) {
      final TextEditingController t = TextEditingController();
      t.text = _dimText(c, d);
      _dims[d] = t;
    }
  }

  String _mm(double m) => (m * 1000).toStringAsFixed(1);

  String _dimText(StudioComponent c, StudioDimension d) {
    final double? v = readDim(c, d);
    if (v == null) return '';
    return (d.unit == 'mm') ? _mm(v) : v.toString();
  }

  double? _parseField(String text) {
    final double? v = double.tryParse(text.trim());
    return (v == null || v.isFinite) ? v : null;
  }

  void _commitPose() {
    final StudioComponent? c = _c.selected;
    if (c == null) return;
    final double? x = _parseField(_x.text);
    final double? y = _parseField(_y.text);
    final double? r = _parseField(_rot.text);
    if (x == null || y == null || r == null) {
      _sync(c); // restore displayed values
      return;
    }
    _c.applyProperties(
      xM: x / 1000,
      yM: y / 1000,
      rotationRad: r * 3.141592653589793 / 180,
    );
  }

  void _commitDim(StudioDimension d) {
    final StudioComponent? c = _c.selected;
    if (c == null) return;
    final TextEditingController? t = _dims[d];
    if (t == null) return;
    double? v = _parseField(t.text);
    if (v == null) {
      t.text = _dimText(c, d);
      return;
    }
    if (d == StudioDimension.teeth && v != v.roundToDouble()) {
      t.text = _dimText(c, d);
      _notify('Gear teeth must be a whole number.');
      return;
    }
    if (d.unit == 'mm') v = v / 1000;
    final String? error =
        _c.applyProperties(dims: _buildDims(c, <StudioDimension, double>{d: v}));
    if (error != null) {
      // Geometry must never silently change: restore the real value.
      t.text = _dimText(c, d);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final StudioController sc = ref.watch(studioControllerProvider);
    final StudioComponent? c = sc.selected;
    if (c == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Text('No component selected.'),
      );
    }
    _sync(c);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (BuildContext ctx, ScrollController scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl),
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextField(
                        controller: _name,
                        style: AppTypography.sectionTitle,
                        decoration: const InputDecoration(
                          labelText: 'Component name',
                          isDense: true,
                        ),
                        onSubmitted: (_) =>
            _c.applyProperties(name: _name.text.trim()),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${kindLabel(c.kind)} · id ${c.id}',
                        style: AppTypography.cardSubtitle.copyWith(
                            color: AppColors.ink400, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _section('Pose'),
            _poseRow(c),
            const SizedBox(height: AppSpacing.sm),
            _section('Dimensions'),
            ...dimensionsFor(c).map((StudioDimension d) => _dimField(c, d)),
            if (c.kind == StudioComponentKind.motor)
              DropdownButtonFormField<String>(
                itemHeight: null,
                isExpanded: true,
                isDense: false,
                value: c.dims.direction ?? 'counterclockwise',
                decoration: const InputDecoration(labelText: 'Motor direction'),
                items: const [
                  DropdownMenuItem(value: 'counterclockwise', child: Text('Counterclockwise')),
                  DropdownMenuItem(value: 'clockwise', child: Text('Clockwise')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  final error = _c.applyProperties(dims: _buildDims(c, const {}, direction: value));
                  if (error != null) _notify(error);
                },
              ),
            const SizedBox(height: AppSpacing.sm),
            if (c.kind != StudioComponentKind.belt) ...<Widget>[
              _section('Provenance'),
              _materialField(c),
              if (c.kind == StudioComponentKind.bearing) _bearingField(c),
              if (c.kind == StudioComponentKind.belt) _beltField(c),
              const SizedBox(height: AppSpacing.sm),
            ] else ...<Widget>[
              _section('Provenance'),
              _beltField(c),
              const SizedBox(height: AppSpacing.sm),
            ],
            _section('Constraints'),
            ..._constraintRows(c),
            const SizedBox(height: AppSpacing.sm),
            _section('Connect'),
            _connectControls(c),
            const SizedBox(height: AppSpacing.lg),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => _c.duplicateSelected(),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Duplicate'),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => _c.deleteSelected(),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Delete'),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                ),
                const SizedBox(height: AppSpacing.sm),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    minimumSize: const Size(0, AppSizes.actionHeight),
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Text(title, style: AppTypography.sectionTitle),
      );

  Widget _poseRow(StudioComponent c) {
    return Column(
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _x,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'X position (mm)', isDense: true),
              onSubmitted: (_) => _commitPose(),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _y,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Y position (mm)', isDense: true),
              onSubmitted: (_) => _commitPose(),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _rot,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Rotation (deg)', isDense: true),
              onSubmitted: (_) => _commitPose(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        // Accessible nudge alternatives to dragging on canvas.
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            const Text('Nudge', style: AppTypography.fieldLabel),
            const SizedBox(width: AppSpacing.sm),
            for (final (String label, double dx, double dy)
                in <(String, double, double)>[
              ('← −X', -1, 0),
              ('→ +X', 1, 0),
              ('↑ +Y', 0, 1),
              ('↓ −Y', 0, -1),
            ])
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: OutlinedButton(
                  onPressed: () => _c.nudgeSelected(
                      dx * _c.snapSpacingM, dy * _c.snapSpacingM),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, AppSpacing.minTouchTarget),
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  ),
                  child: Text(label,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _dimField(StudioComponent c, StudioDimension d) {
    if (d == StudioDimension.arrangement) {
      // Enum-valued dimension: open vs crossed belt (c03/c04 maths).
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: DropdownButtonFormField<String>(
          itemHeight: null,
          isExpanded: true,
          isDense: false,
          value: c.dims.arrangement ?? 'open',
          decoration: const InputDecoration(
            labelText: 'Belt arrangement',
            isDense: true,
            helperText: 'open = same sense · crossed = opposite sense',
          ),
          items: const <DropdownMenuItem<String>>[
            DropdownMenuItem<String>(
                value: 'open', child: Text('open (same direction)')),
            DropdownMenuItem<String>(
                value: 'crossed', child: Text('crossed (opposite)')),
          ],
          onChanged: (String? v) {
            if (v == null) return;
            final String? error = _c.applyProperties(
                dims: _buildDims(c, const <StudioDimension, double>{})
                    .copyWithArrangement(v));
            if (error != null) {
              _notify(error);
            }
          },
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextField(
        controller: _dims[d],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: '${dimensionLabelFor(d)} (${d.unit})',
          isDense: true,
          helperText: dimensionHintFor(d),
        ),
        onSubmitted: (_) => _commitDim(d),
        onEditingComplete: () => _commitDim(d),
      ),
    );
  }

  /// Rebuilds the full [StudioDims] from the component's current
  /// values with [changes] applied (the DTO is immutable; one field
  /// still travels as a complete, validated value set).
  StudioDims _buildDims(
    StudioComponent c,
    Map<StudioDimension, double> changes, {
    String? direction,
  }) {
    double? get(StudioDimension d) =>
        changes[d] ?? readDim(c, d);
    return StudioDims(
      teeth: get(StudioDimension.teeth)?.round(),
      moduleM: get(StudioDimension.module),
      boreM: get(StudioDimension.bore),
      outerM: get(StudioDimension.outer),
      widthM: get(StudioDimension.width),
      lengthM: get(StudioDimension.length),
      diameterM: get(StudioDimension.diameter),
      pitchDiameterM: get(StudioDimension.pitchDiameter),
      bodyDiameterM: get(StudioDimension.bodyDiameter),
      crankM: get(StudioDimension.crank),
      couplerM: get(StudioDimension.coupler),
      rockerM: get(StudioDimension.rocker),
      groundM: get(StudioDimension.ground),
      arrangement: c.dims.arrangement,
      branch: c.dims.branch,
      crankAngle0: c.dims.crankAngle0,
      rpm: get(StudioDimension.rpm),
      direction: direction ?? c.dims.direction,
    );
  }

  Widget _materialField(StudioComponent c) {
    final List<String?> ids = <String?>[null, ...materialChoices().keys];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: DropdownButtonFormField<String?>(
        itemHeight: null,
        isDense: false,
        value: c.materialRef,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Verified material (Phase 02 library)',
          isDense: true,
        ),
        items: <DropdownMenuItem<String?>>[
          const DropdownMenuItem<String?>(
              value: null, child: Text('Generic educational')),
          for (final MapEntry<String, String> entry in materialChoices().entries)
            DropdownMenuItem<String?>(value: entry.key, child: Text(entry.value)),
        ],
        onChanged: (String? v) {
          if (v == null) {
            _c.applyProperties(
                clearMaterial: true, provenance: 'generic-educational');
          } else {
            _c.applyProperties(materialRef: v);
          }
        },
      ),
    );
  }

  Widget _bearingField(StudioComponent c) {
    return FutureBuilder<List<StudioCatalogueChoice>>(
      future: studioBearingChoices(ref.read(appDatabaseProvider)),
      builder: (BuildContext ctx, AsyncSnapshot<List<StudioCatalogueChoice>> snap) {
        final List<StudioCatalogueChoice> list = snap.data ?? const <StudioCatalogueChoice>[];
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              snap.connectionState == ConnectionState.waiting
                  ? 'Loading catalogue…'
                  : 'Catalogue records not imported yet — Phase 08 → Data '
                      'Storage → Import catalogue. Provenance stays '
                      '“generic educational” until then.',
              style: AppTypography.cardSubtitle.copyWith(color: AppColors.ink500),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: DropdownButtonFormField<String>(
            itemHeight: null,
            isDense: false,
            value: c.catalogRef,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Verified catalogue reference (Phase 08)',
              isDense: true,
              helperText: 'Adopts the catalogue bore, outside diameter and width.',
            ),
            items: <DropdownMenuItem<String>>[
              const DropdownMenuItem<String>(
                  value: null, child: Text('None (generic)')),
              for (final StudioCatalogueChoice ch in list)
                DropdownMenuItem<String>(value: ch.id, child: Text(ch.label)),
            ],
            onChanged: (String? v) {
              if (v == null) {
                _c.applyProperties(
                    clearCatalog: true,
                    provenance: 'generic-educational');
                return;
              }
              final StudioCatalogueChoice? choice = list
                  .where((StudioCatalogueChoice e) => e.id == v)
                  .firstOrNull;
              if (choice == null) return;
              _c.applyProperties(
                catalogRef: v,
                provenance: 'catalogue-verified',
                dims: _buildDims(c, choice.dims),
              );
            },
          ),
        );
      },
    );
  }

  Widget _beltField(StudioComponent c) {
    return FutureBuilder<List<StudioCatalogueChoice>>(
      future: studioBeltChoices(ref.read(appDatabaseProvider)),
      builder: (BuildContext ctx, AsyncSnapshot<List<StudioCatalogueChoice>> snap) {
        final List<StudioCatalogueChoice> list =
            snap.data ?? const <StudioCatalogueChoice>[];
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              'No belt catalogue records imported — designation only stays '
              'generic.',
              style: AppTypography.cardSubtitle.copyWith(color: AppColors.ink500),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: DropdownButtonFormField<String>(
            itemHeight: null,
            isDense: false,
            value: c.catalogRef,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Verified belt designation (Phase 08)',
              isDense: true,
              helperText: 'Records the reference only — belt geometry stays '
                  'the entered pitch/diameter.',
            ),
            items: <DropdownMenuItem<String>>[
              const DropdownMenuItem<String>(
                  value: null, child: Text('None (generic)')),
              for (final StudioCatalogueChoice ch in list)
                DropdownMenuItem<String>(value: ch.id, child: Text(ch.label)),
            ],
            onChanged: (String? v) => _c.applyProperties(
              catalogRef: v,
              clearCatalog: v == null,
              provenance:
                  v == null ? 'generic-educational' : 'catalogue-verified',
            ),
          ),
        );
      },
    );
  }

  List<Widget> _constraintRows(StudioComponent c) {
    final StudioController sc = _c;
    final List<StudioConstraint> attached = sc.assembly.constraints
        .where((StudioConstraint k) =>
            k.fromComponentId == c.id || k.toComponentId == c.id)
        .toList();
    if (attached.isEmpty) {
      return <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text('No constraints yet.',
              style: AppTypography.cardSubtitle.copyWith(color: AppColors.ink500)),
        ),
      ];
    }
    return <Widget>[
      for (final StudioConstraint k in attached)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  constraintRowLabel(sc.assembly, k),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              TextButton(
                onPressed: () => _editConstraint(k),
                child: const Text('Edit', style: TextStyle(fontSize: 12)),
              ),
              TextButton(
                onPressed: () => _c.removeConstraint(k.id),
                child: Text('Remove',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.danger)),
              ),
            ],
          ),
        ),
    ];
  }

  Future<void> _editConstraint(StudioConstraint k) async {
    final StudioComponent? comp = _c.assembly.componentById(k.fromComponentId);
    final StudioComponent? other = _c.assembly.componentById(k.toComponentId);
    if (comp == null || other == null) return;
    String fromPort = k.fromPortId;
    String toPort = k.toPortId;
    String kind = k.kind.name;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) set) =>
            AlertDialog(
      scrollable: true,
          title: const Text('Edit constraint'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Kind', style: AppTypography.fieldLabel),
              DropdownButton<String>(
                itemHeight: null,
                value: kind,
                isExpanded: true,
                items: <DropdownMenuItem<String>>[
                  for (final StudioConstraintKind kk
                      in StudioConstraintKind.values)
                    DropdownMenuItem<String>(
                        value: kk.name, child: Text(kk.label)),
                ],
                onChanged: (String? v) => set(() => kind = v ?? kind),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('${comp.name} port', style: AppTypography.fieldLabel),
              DropdownButton<String>(
                itemHeight: null,
                value: fromPort,
                isExpanded: true,
                items: <DropdownMenuItem<String>>[
                  for (final StudioPort p in portsOf(comp))
                    DropdownMenuItem<String>(
                        value: p.id, child: Text(p.id)),
                ],
                onChanged: (String? v) => set(() => fromPort = v ?? fromPort),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('${other.name} port', style: AppTypography.fieldLabel),
              DropdownButton<String>(
                itemHeight: null,
                value: toPort,
                isExpanded: true,
                items: <DropdownMenuItem<String>>[
                  for (final StudioPort p in portsOf(other))
                    DropdownMenuItem<String>(
                        value: p.id, child: Text(p.id)),
                ],
                onChanged: (String? v) => set(() => toPort = v ?? toPort),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final String? error = _c.reconnectConstraint(
      k.id,
      fromPort: fromPort,
      toPort: toPort,
      kind: StudioConstraintKind.values
          .where((StudioConstraintKind e) => e.name == kind)
          .first,
    );
    if (error != null) {
      _notify(error);
    }
  }

  void _notify(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Widget _connectControls(StudioComponent c) {
    final StudioController sc = _c;
    final List<StudioComponent> others = sc.assembly.components
        .where((StudioComponent e) => e.id != c.id)
        .toList();
    if (c.kind == StudioComponentKind.belt && others.isEmpty) {
      return const Text('Add pulleys before connecting this belt.');
    }
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _connectDialog(c, others),
            icon: const Icon(Icons.add_link_rounded, size: 16),
            label: const Text('Add constraint…'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppSizes.actionHeight),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _connectDialog(
      StudioComponent c, List<StudioComponent> others) async {
    String? localPort = portsOf(c).firstOrNull?.id;
    String? remote = null;
    StudioConstraintKind kind = StudioConstraintKind.fixed;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) set) {
          // Infer a sensible default kind from the chosen pair.
          return AlertDialog(
            title: const Text('Add constraint'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('${c.name} port', style: AppTypography.fieldLabel),
                  DropdownButton<String>(
                    itemHeight: null,
                    value: localPort,
                    isExpanded: true,
                    items: <DropdownMenuItem<String>>[
                      for (final StudioPort p in portsOf(c))
                        DropdownMenuItem<String>(
                            value: p.id, child: Text(p.id)),
                    ],
                    onChanged: (String? v) =>
                        set(() => localPort = v ?? localPort),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Connect to', style: AppTypography.fieldLabel),
                  DropdownButton<String>(
                    itemHeight: null,
                    value: remote,
                    isExpanded: true,
                    hint: const Text('Component · port'),
                    items: <DropdownMenuItem<String>>[
                      if (c.kind != StudioComponentKind.belt)
                        const DropdownMenuItem<String>(
                          value: '__ground__::world',
                          child: Text('World / ground'),
                        ),
                      for (final StudioComponent o in others)
                        for (final StudioPort p in portsOf(o))
                          DropdownMenuItem<String>(
                            value: '${o.id}::${p.id}',
                            child: Text('${o.name} · ${p.id}'),
                          ),
                    ],
                    onChanged: (String? v) => set(() {
                      remote = v;
                      if (v != null) {
                        final String remoteCompId = v.split('::').first;
                        final StudioComponent? rc =
                            _c.assembly.componentById(remoteCompId);
                        kind = remoteCompId == kStudioGroundId &&
                                c.kind == StudioComponentKind.linkage
                            ? StudioConstraintKind.grounded
                            : _inferKind(c, rc);
                      }
                    }),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Constraint kind', style: AppTypography.fieldLabel),
                  DropdownButton<StudioConstraintKind>(
                    itemHeight: null,
                    value: kind,
                    isExpanded: true,
                    items: <DropdownMenuItem<StudioConstraintKind>>[
                      for (final StudioConstraintKind k
                          in StudioConstraintKind.values)
                        if (remote == null ||
                            (remote!.startsWith('$kStudioGroundId::')
                                ? (c.kind == StudioComponentKind.linkage
                                    ? k == StudioConstraintKind.grounded
                                    : k == StudioConstraintKind.fixed)
                                : k != StudioConstraintKind.fixed &&
                                  k != StudioConstraintKind.grounded))
                        DropdownMenuItem<StudioConstraintKind>(
                            value: k, child: Text(k.label)),
                    ],
                    onChanged: (StudioConstraintKind? v) =>
                        set(() => kind = v ?? kind),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Connections are validated on Confirm; the dialog never '
                    'moves anything by itself.',
                    style: AppTypography.cardSubtitle
                        .copyWith(color: AppColors.ink500),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Add')),
            ],
          );
        },
      ),
    );
    if (ok != true || remote == null || localPort == null) return;
    final List<String> parts = remote!.split('::');
    final String? error = _c.connect(
      kind: kind,
      fromComponentId: c.id,
      fromPortId: localPort!,
      toComponentId: parts.first,
      toPortId: parts.length > 1 ? parts[1] : 'axis',
    );
    if (error != null) _notify(error);
  }

  StudioConstraintKind _inferKind(StudioComponent a, StudioComponent? b) {
    if (b == null) return StudioConstraintKind.fixed;
    if (a.kind == StudioComponentKind.gear &&
        b.kind == StudioComponentKind.gear) {
      return StudioConstraintKind.gearMesh;
    }
    if (a.kind == StudioComponentKind.belt ||
        b.kind == StudioComponentKind.belt) {
      return StudioConstraintKind.belt;
    }
    if (a.kind == StudioComponentKind.linkage ||
        b.kind == StudioComponentKind.linkage) {
      return StudioConstraintKind.revolute;
    }
    if (a.kind == StudioComponentKind.shaft ||
        b.kind == StudioComponentKind.shaft ||
        a.kind == StudioComponentKind.motor ||
        b.kind == StudioComponentKind.motor) {
      return StudioConstraintKind.coaxial;
    }
    return StudioConstraintKind.coaxial;
  }
}
