/// Fabrication Studio editor state (m41): raw text fields, unit handling,
/// live generation, bounded undo/redo of committed input states, and the
/// separation between the last valid pattern and the current (possibly
/// invalid) form.
///
/// Pure Riverpod; no Flutter imports.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/id.dart';
import '../../tools/domain/materials/material_library.dart';
import '../domain/allowances/allowance_rules.dart';
import '../domain/families/engine_api.dart';
import '../domain/families/family_spec.dart';
import '../domain/pattern/pattern_dto.dart';

/// One undoable committed input state (text + settings only — never the
/// geometry, per the Phase 04 bounded-history rule).
class EditorSnapshot {
  const EditorSnapshot({
    required this.rawText,
    required this.thicknessText,
    required this.quantityText,
    required this.unitSystem,
    required this.allowances,
    required this.materialId,
    required this.userDensity,
    required this.seamFieldText,
  });

  final Map<String, String> rawText;
  final String thicknessText;
  final String quantityText;
  final String unitSystem; // 'mm' | 'in' (lengths); angles always degrees
  final AllowanceSet allowances;
  final String materialId;
  final double? userDensity; // kg/m³ when the user types their own density
  final String seamFieldText;
}

class FabricationEditorState {
  const FabricationEditorState({
    required this.familyId,
    required this.rawText,
    required this.thicknessText,
    required this.quantityText,
    required this.unitSystem,
    required this.allowances,
    required this.materialId,
    required this.userDensity,
    required this.outcome,
    required this.stale,
    required this.canUndo,
    required this.canRedo,
    this.seamFieldText = '0',
  });

  final String familyId;
  final Map<String, String> rawText;
  final String thicknessText;
  final String quantityText;
  final String unitSystem;
  final AllowanceSet allowances;
  final String materialId;
  final double? userDensity;

  /// F01's seam allowance is a form field (per the locked decision);
  /// F02–F04 read the seam from the m44 allowance controls instead.
  final String seamFieldText;

  /// Latest generation result — pattern, refusal, or field issues.
  final GenerationOutcome? outcome;

  /// True when [outcome] does not reflect the current inputs (parse failed,
  /// or fields changed after the last successful generation). Stale geometry
  /// is never exported.
  final bool stale;
  final bool canUndo;
  final bool canRedo;

  FamilySpec? get spec => familySpecById(familyId);

  /// The last valid pattern, kept separately from the invalid form so the
  /// canvas can show the m47/refusal/invalid states honestly.
  PatternDesign? get design => outcome?.design;

  bool get hasIssues => outcome != null && outcome!.issues.isNotEmpty;
}

class FabricationEditorController extends Notifier<FabricationEditorState> {
  static const int kMaxUndoDepth = 20;

  final List<EditorSnapshot> _undo = <EditorSnapshot>[];
  final List<EditorSnapshot> _redo = <EditorSnapshot>[];
  late EditorSnapshot _lastCommitted;

  /// The saved design this editor session is editing (null = unsaved
  /// new design). Save bumps [loadedRevision] and keeps the id, so a
  /// reopened design saves as a new revision of the SAME row instead of
  /// silently forking.
  String? loadedDesignId;
  int loadedRevision = 0;

  @override
  FabricationEditorState build() {
    final String initial = kFamilySpecs.first.familyId;
    final FabricationEditorState initialState = _stateFor(initial);
    _lastCommitted = _snapshotOf(initialState);
    return initialState;
  }

  /// Switch to another family (m40 → m41): history clears, defaults load.
  void selectFamily(String familyId) {
    if (familyId == state.familyId) return;
    _undo.clear();
    _redo.clear();
    loadedDesignId = null;
    loadedRevision = 0;
    state = _stateFor(familyId);
    _lastCommitted = _snapshotOf(state);
  }

  /// Reopen a saved design: the STORED inputs and the STORED pattern are
  /// restored verbatim — the historical geometry, revision and material
  /// snapshot are never silently regenerated. Only staleness is
  /// recomputed (stored fingerprint vs the live request), so editing
  /// afterwards regenerates honestly from the restored fields.
  void loadDesign({
    required String designId,
    required int revision,
    required String inputsJson,
    required String patternJson,
  }) {
    _undo.clear();
    _redo.clear();
    Object? decodedInputs;
    try {
      decodedInputs = jsonDecode(inputsJson);
    } on Object {
      decodedInputs = null;
    }
    final Map<String, Object?> inputs = decodedInputs is Map<String, Object?>
        ? decodedInputs
        : <String, Object?>{};
    final Map<String, String> raw = <String, String>{};
    final Object? rawText = inputs['rawText'];
    if (rawText is Map) {
      rawText.forEach((Object? k, Object? v) {
        if (k is String && v is String) raw[k] = v;
      });
    }
    PatternDesign? stored;
    try {
      final Object? decoded = jsonDecode(patternJson);
      if (decoded is Map<String, Object?>) {
        stored = PatternDesign.fromJson(decoded);
      }
    } on Object {
      stored = null;
    }
    final AllowanceSet allowances = inputs['allowances'] is Map<String, Object?>
        ? AllowanceSet.fromJson(inputs['allowances'] as Map<String, Object?>)
        : const AllowanceSet();
    final FabricationEditorState base = FabricationEditorState(
      familyId: state.familyId,
      rawText: raw.isNotEmpty
          ? raw
          : Map<String, String>.from(state.rawText),
      thicknessText: (inputs['thicknessText'] as String?) ?? state.thicknessText,
      quantityText: (inputs['quantityText'] as String?) ?? state.quantityText,
      unitSystem: (inputs['unitSystem'] as String?) ?? state.unitSystem,
      allowances: allowances,
      materialId: (inputs['materialId'] as String?) ?? state.materialId,
      userDensity: (inputs['userDensity'] as num?)?.toDouble(),
      seamFieldText: (inputs['seamFieldText'] as String?) ?? '0',
      outcome: stored == null
          ? null
          : GenerationOutcome(design: stored, issues: const <ValidationIssue>[]),
      stale: false,
      canUndo: false,
      canRedo: false,
    );
    // Staleness: stored fingerprint vs the live request built from the
    // restored fields (same comparison the export gate uses).
    state = base;
    final EngineRequest? req = _request(base);
    final bool stale = req == null ||
        stored == null ||
        stored.inputFingerprint != inputFingerprint(req);
    state = FabricationEditorState(
      familyId: base.familyId,
      rawText: base.rawText,
      thicknessText: base.thicknessText,
      quantityText: base.quantityText,
      unitSystem: base.unitSystem,
      allowances: base.allowances,
      materialId: base.materialId,
      userDensity: base.userDensity,
      seamFieldText: base.seamFieldText,
      outcome: base.outcome,
      stale: stale,
      canUndo: false,
      canRedo: false,
    );
    loadedDesignId = designId;
    loadedRevision = revision;
    _lastCommitted = _snapshotOf(state);
  }

  /// Forget the loaded design (after delete, or starting fresh).
  void clearLoadedDesign() {
    loadedDesignId = null;
    loadedRevision = 0;
  }

  /// Edit one field's raw text — live geometry regenerates, but no undo
  /// snapshot is taken (snapshots are committed states, not keystrokes).
  void setField(String id, String text) {
    final Map<String, String> next = Map<String, String>.from(state.rawText);
    next[id] = text;
    state = _rebuild(rawText: next);
  }

  void setThickness(String text) => state = _rebuild(thicknessText: text);

  void setQuantity(String text) => state = _rebuild(quantityText: text);

  void setUnitSystem(String system) {
    if (system == state.unitSystem) return;
    _commit();
    state = _rebuild(unitSystem: system);
    _lastCommitted = _snapshotOf(state);
  }

  /// F01 seam form field.
  void setSeamField(String text) => state = _rebuild(seamFieldText: text);

  void setAllowances(AllowanceSet allowances) {
    _commit();
    state = _rebuild(allowances: allowances);
    _lastCommitted = _snapshotOf(state);
  }

  void setMaterial(String materialId, {double? userDensity}) {
    _commit();
    state = _rebuild(materialId: materialId, userDensity: userDensity);
    _lastCommitted = _snapshotOf(state);
  }

  /// Explicit Generate — also commits the current inputs for undo.
  void generate() {
    _undo.add(_lastCommitted);
    if (_undo.length > kMaxUndoDepth) _undo.removeAt(0);
    _redo.clear();
    state = _rebuild();
    _lastCommitted = _snapshotOf(state);
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshotOf(state));
    final EditorSnapshot snap = _undo.removeLast();
    state = _restore(snap);
    _lastCommitted = _snapshotOf(state);
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshotOf(state));
    final EditorSnapshot snap = _redo.removeLast();
    state = _restore(snap);
    _lastCommitted = _snapshotOf(state);
  }

  // ── internals ──────────────────────────────────────────────────────────

  EditorSnapshot _snapshotOf(FabricationEditorState s) => EditorSnapshot(
        rawText: Map<String, String>.from(s.rawText),
        thicknessText: s.thicknessText,
        quantityText: s.quantityText,
        unitSystem: s.unitSystem,
        allowances: s.allowances,
        materialId: s.materialId,
        userDensity: s.userDensity,
        seamFieldText: s.seamFieldText,
      );

  void _commit() {
    _undo.add(_snapshotOf(state));
    if (_undo.length > kMaxUndoDepth) _undo.removeAt(0);
    _redo.clear();
  }

  FabricationEditorState _stateFor(String familyId) {
    final FamilySpec spec = familySpecById(familyId)!;
    final Map<String, String> raw = <String, String>{
      for (final FamilyFieldSpec f in spec.fields)
        f.id: _formatDefault(spec.defaultEntered[f.id] ?? 0),
    };
    return _compute(FabricationEditorState(
      familyId: familyId,
      rawText: raw,
      thicknessText: '0',
      quantityText: '1',
      unitSystem: 'mm',
      allowances: const AllowanceSet(),
      materialId: 'astm-a36',
      userDensity: null,
      seamFieldText: '0',
      outcome: null,
      stale: true,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
    ));
  }

  FabricationEditorState _rebuild({
    Map<String, String>? rawText,
    String? thicknessText,
    String? quantityText,
    String? unitSystem,
    AllowanceSet? allowances,
    String? materialId,
    double? userDensity,
    String? seamFieldText,
  }) {
    final FabricationEditorState base = FabricationEditorState(
      familyId: state.familyId,
      rawText: rawText ?? state.rawText,
      thicknessText: thicknessText ?? state.thicknessText,
      quantityText: quantityText ?? state.quantityText,
      unitSystem: unitSystem ?? state.unitSystem,
      allowances: allowances ?? state.allowances,
      materialId: materialId ?? state.materialId,
      userDensity: userDensity ?? state.userDensity,
      seamFieldText: seamFieldText ?? state.seamFieldText,
      outcome: state.outcome,
      stale: state.stale,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
    );
    return _compute(base);
  }

  FabricationEditorState _restore(EditorSnapshot snap) => _compute(
        FabricationEditorState(
          familyId: state.familyId,
          rawText: Map<String, String>.from(snap.rawText),
          thicknessText: snap.thicknessText,
          quantityText: snap.quantityText,
          unitSystem: snap.unitSystem,
          allowances: snap.allowances,
          materialId: snap.materialId,
          userDensity: snap.userDensity,
          seamFieldText: snap.seamFieldText,
          outcome: state.outcome,
          stale: true,
          canUndo: _undo.isNotEmpty,
          canRedo: _redo.isNotEmpty,
        ),
      );

  static String _formatDefault(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
    return '$v';
  }

  double? _parseLength(String text, String unitSystem) {
    final double? v = double.tryParse(text.trim());
    if (v == null || !v.isFinite) return null;
    return unitSystem == 'in' ? v * 0.0254 : v * 0.001;
  }

  double? _parseAngleDeg(String text) {
    final double? v = double.tryParse(text.trim());
    if (v == null || !v.isFinite) return null;
    return v * 3.141592653589793 / 180.0;
  }

  double? _parseCount(String text) {
    final double? v = double.tryParse(text.trim());
    if (v == null || !v.isFinite) return null;
    return v;
  }

  /// Convert the current form to an [EngineRequest] (SI canonical), or null
  /// when a required number cannot be parsed (the outcome then carries the
  /// field issues and the previous pattern is marked stale).
  EngineRequest? _request(FabricationEditorState form) {
    final FamilySpec? spec = form.spec;
    if (spec == null) return null;
    final Map<String, double> canonical = <String, double>{};
    final Map<String, double> entered = <String, double>{};
    final Map<String, String> units = <String, String>{};
    for (final FamilyFieldSpec f in spec.fields) {
      final String raw = form.rawText[f.id] ?? '';
      double? v;
      final double? typed = double.tryParse(raw.trim());
      switch (f.kind) {
        case FamilyFieldKind.length:
          v = _parseLength(raw, form.unitSystem);
          units[f.id] = form.unitSystem;
          break;
        case FamilyFieldKind.angle:
          v = _parseAngleDeg(raw);
          units[f.id] = '°';
          break;
        case FamilyFieldKind.count:
          v = _parseCount(raw);
          units[f.id] = 'pcs';
          break;
      }
      if (v == null || typed == null) return null;
      canonical[f.id] = v;
      entered[f.id] = typed;
    }
    final double? thickness = _parseLength(form.thicknessText, form.unitSystem);
    if (thickness == null) return null;
    final int? qty = int.tryParse(form.quantityText.trim());
    if (qty == null || qty < 1) return null;

    // F01: seam comes from the form field; other families use m44.
    AllowanceSet allowances = form.allowances;
    if (spec.familyId == 'cylinder') {
      final double? seam = _parseLength(form.seamFieldText, form.unitSystem);
      if (seam == null || seam < 0) return null;
      allowances = AllowanceSet(
        seamEnabled: seam > 0,
        seamOverlapM: seam,
        contourAdjustments:
            seam > 0 ? const <String>['seam'] : const <String>[],
        kerfM: form.allowances.kerfM,
      );
    }

    return EngineRequest(
      enteredValues: entered,
      enteredUnits: units,
      canonical: canonical,
      selects: <String, String>{'unitSystem': form.unitSystem},
      allowances: allowances,
      material: materialSnapshot(form.materialId, form.userDensity),
      thicknessM: thickness,
      quantity: qty,
      designId: newUuidV4(),
      revision: 1,
      generatedAt: DateTime.now(),
    );
  }

  /// Phase 03 library record → DTO snapshot. The snapshot revision is the
  /// record content hash (MaterialRecord has no revision field).
  MaterialSnapshot? libraryMaterialSnapshot(String materialId) {
    final MaterialRecord? rec = materialById(materialId);
    if (rec == null) return null;
    final MaterialProperty? dens = rec.property('density');
    final String payload = <String>[
      rec.id,
      rec.designation,
      rec.condition,
      '${dens?.value ?? ''}',
      '${dens?.unit ?? ''}',
      '${dens?.basis ?? ''}',
    ].join('|');
    final String revision =
        sha256.convert(utf8.encode(payload)).toString().substring(0, 16);
    return MaterialSnapshot(
      materialId: rec.id,
      grade: rec.designation,
      condition: rec.condition,
      revision: 'phase03-materials-$revision',
      densityKgM3: (dens?.value ?? 0).toDouble(),
      densityBasis: 'library-reference',
      sources: <String>[
        for (final MaterialSource src in rec.sources)
          src.url ?? '${src.title} — ${src.locator}',
      ],
    );
  }

  MaterialSnapshot materialSnapshot(String materialId, double? userDensity) {
    final MaterialSnapshot? library = libraryMaterialSnapshot(materialId);
    if (userDensity != null && userDensity > 0) {
      return MaterialSnapshot(
        materialId: materialId,
        grade: library?.grade ?? materialId,
        condition: library?.condition ?? 'user-entered',
        revision: library?.revision ?? 'user-density',
        densityKgM3: userDensity,
        densityBasis: 'user-entered',
        sources: library?.sources ?? const <String>['User-entered density'],
      );
    }
    return library ??
        MaterialSnapshot(
          materialId: materialId,
          grade: materialId,
          condition: 'unknown',
          revision: 'none',
          densityKgM3: 0,
          densityBasis: 'library-reference',
          sources: const <String>[],
        );
  }

  FabricationEditorState _compute(FabricationEditorState base) {
    final FamilySpec? spec = base.spec;
    if (spec == null) return base;
    // Compute from the supplied form without reading or publishing state.
    // build() calls this before the notifier has an initial state.
    final EngineRequest? req = _request(base);
    if (req == null) {
      // Unparseable form: keep the last pattern (the canvas never blanks
      // mid-edit) but attach the parse issue so the fields can show it,
      // and mark the kept pattern stale.
      return FabricationEditorState(
        familyId: base.familyId,
        rawText: base.rawText,
        thicknessText: base.thicknessText,
        quantityText: base.quantityText,
        unitSystem: base.unitSystem,
        allowances: base.allowances,
        materialId: base.materialId,
        userDensity: base.userDensity,
        seamFieldText: base.seamFieldText,
        outcome: GenerationOutcome(
          design: base.outcome?.design,
          issues: const <ValidationIssue>[
            ValidationIssue(
              code: 'parse',
              message: 'Enter a valid number in every field.',
            ),
          ],
        ),
        stale: true,
        canUndo: _undo.isNotEmpty,
        canRedo: _redo.isNotEmpty,
      );
    }
    final GenerationOutcome outcome = spec.engine.generate(req);
    final bool stale = outcome.design != null &&
        outcome.design!.inputFingerprint != inputFingerprint(req);
    return FabricationEditorState(
      familyId: base.familyId,
      rawText: base.rawText,
      thicknessText: base.thicknessText,
      quantityText: base.quantityText,
      unitSystem: base.unitSystem,
      allowances: base.allowances,
      materialId: base.materialId,
      userDensity: base.userDensity,
      seamFieldText: base.seamFieldText,
      outcome: outcome,
      // A refusal or field issues with no design means there is nothing
      // current to show — mark stale so exports stay blocked.
      stale: outcome.design == null ? true : stale,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
    );
  }
}

final NotifierProvider<FabricationEditorController, FabricationEditorState>
    fabricationEditorProvider =
    NotifierProvider<FabricationEditorController, FabricationEditorState>(
  FabricationEditorController.new,
  name: 'fabricationEditor',
);
