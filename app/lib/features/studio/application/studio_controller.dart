/// m71 studio controller: document editing (bounded undo/redo),
/// viewport, selection and the simulation clock — a ChangeNotifier
/// held by a Riverpod provider so the motion and export screens can
/// read the SAME live session.
///
/// Rules enforced here:
///  * world coordinates (metres) and viewport (px, px/m) are separate;
///    zoom never rewrites a component position;
///  * history stores whole-document snapshots BEFORE each committed
///    operation — deletion + its constraints are one entry, a drag is
///    one entry (captured at gesture start, committed only if it
///    moved), and playback writes NOTHING to history;
///  * history is bounded to [kMaxHistoryDepth];
///  * geometry edits are validated before they apply — invalid numbers
///    are refused, never silently adjusted.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/assembly_dto.dart';
import '../domain/component_geometry.dart';
import '../domain/constraints.dart';
import '../domain/kinematics_engine.dart';
import '../domain/studio_types.dart';

/// Viewport transform: world metres ↔ screen pixels. Pure maths —
/// zooming changes only these numbers, never the assembly.
class StudioViewport {
  double scale = 400; // px per metre
  double centreX = 0; // world point at screen centre
  double centreY = 0;

  OffsetLike worldToScreen(
          double wx, double wy, double width, double height) =>
      OffsetLike(
        width / 2 + (wx - centreX) * scale,
        height / 2 - (wy - centreY) * scale, // world +y up, screen +y down
      );

  OffsetLike screenToWorld(
          double sx, double sy, double width, double height) =>
      OffsetLike(
        centreX + (sx - width / 2) / scale,
        centreY - (sy - height / 2) / scale,
      );

  void zoomBy(double factor,
      {double minScale = 8, double maxScale = 8000}) {
    scale = (scale * factor).clamp(minScale, maxScale).toDouble();
  }

  /// Fits content of [radiusM] around (cx, cy) into the view.
  void fit(double cx, double cy, double radiusM, double width,
      double height) {
    if (radiusM <= 0 || width <= 0 || height <= 0) return;
    final double pad = 0.8;
    final double s =
        math.min((width * pad) / (2 * radiusM), (height * pad) / (2 * radiusM));
    scale = s.clamp(8.0, 8000.0);
    centreX = cx;
    centreY = cy;
  }

  void reset() {
    scale = 400;
    centreX = 0;
    centreY = 0;
  }
}

/// Minimal offset so this file's API stays free of dart:ui.
class OffsetLike {
  const OffsetLike(this.dx, this.dy);
  final double dx;
  final double dy;
}

/// What the palette can add (approved families only).
enum StudioPaletteItem { gear, shaft, bearing, pulley, belt, linkage, motor }

class StudioController extends ChangeNotifier {
  StudioController() : assembly = _emptyAssembly();

  /// The editable document. Always non-null; replaced wholesale on
  /// undo/redo/load.
  MechanicalAssembly assembly;

  /// Persisted row id (null for a never-saved draft).
  String? persistedId;

  bool dirty = false;
  String? selectedId;

  final StudioViewport viewport = StudioViewport();
  bool gridOn = true;
  bool snapOn = true;

  /// Snap step, metres (10 mm default; cycle 1/5/10/25 mm).
  double snapSpacingM = 0.010;

  final SimulationClock clock = SimulationClock();

  /// Set when playback hits an unreachable linkage or an unsupported
  /// model — playback stops and the banner explains why.
  String? simBlockReason;

  final List<Map<String, Object?>> _undo = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _redo = <Map<String, Object?>>[];
  Map<String, Object?>? _gestureBefore;

  KinematicsModel? _kinematicsCache;
  String? _kinematicsCacheKey;

  static MechanicalAssembly _emptyAssembly() => MechanicalAssembly(
        id: 'draft',
        name: 'Untitled assembly',
        revision: 0,
        projectId: null,
        components: const <StudioComponent>[],
        constraints: const <StudioConstraint>[],
        enteredUnits: 'mm',
        engineVersion: kAssemblyEngineVersion,
      );

  // ── Kinematics (cached per document content) ───────────────────────

  KinematicsModel get kinematics {
    final String key = _contentKey();
    if (_kinematicsCache == null || _kinematicsCacheKey != key) {
      _kinematicsCache = buildKinematics(assembly);
      _kinematicsCacheKey = key;
    }
    return _kinematicsCache!;
  }

  String _contentKey() => assembly.toJson().toString();

  // ── History (bounded structured snapshots) ─────────────────────────

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Snapshot the CURRENT document as the undo point for the next
  /// mutation. One call per committed operation — never per frame.
  void _pushUndo() {
    _undo.add(assembly.toJson());
    if (_undo.length > kMaxHistoryDepth) _undo.removeAt(0);
    _redo.clear();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(assembly.toJson());
    _restore(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(assembly.toJson());
    _restore(_redo.removeLast());
  }

  void _restore(Map<String, Object?> snap) {
    try {
      assembly = MechanicalAssembly.fromJson(snap);
    } on AssemblyFormatException {
      // Snapshots come from toJson of a valid document; if one ever
      // fails to parse, keep the current document rather than crash.
      return;
    }
    if (selectedId != null && assembly.componentById(selectedId!) == null) {
      selectedId = null;
    }
    dirty = true;
    _invalidate();
  }

  // ── Document lifecycle ─────────────────────────────────────────────

  void loadDocument(MechanicalAssembly doc, {String? id}) {
    assembly = doc;
    persistedId = id;
    dirty = false;
    selectedId = null;
    _undo.clear();
    _redo.clear();
    _gestureBefore = null;
    clock.reset();
    clock.setPlaying(false);
    simBlockReason = null;
    _invalidate();
  }

  void startNewDraft({String name = 'Untitled assembly'}) {
    assembly = _emptyAssembly().copyWith(name: name);
    persistedId = null;
    dirty = false;
    selectedId = null;
    _undo.clear();
    _redo.clear();
    _gestureBefore = null;
    clock.reset();
    clock.setPlaying(false);
    simBlockReason = null;
    _invalidate();
  }

  void rename(String name) {
    if (name.isEmpty || name == assembly.name) return;
    _pushUndo();
    assembly = assembly.copyWith(name: name);
    dirty = true;
    _invalidate();
  }

  void setProject(String? projectId) {
    if (projectId == assembly.projectId) return;
    _pushUndo();
    assembly = projectId == null
        ? assembly.copyWith(clearProject: true)
        : assembly.copyWith(projectId: projectId);
    dirty = true;
    _invalidate();
  }

  /// Called after a successful repository save.
  void markSaved(String id, {MechanicalAssembly? savedDocument, int? revision}) {
    persistedId = id;
    final bool unchanged = savedDocument == null ||
        assembly.toJson().toString() == savedDocument.toJson().toString();
    assembly = assembly.copyWith(id: id, revision: revision);
    dirty = !unchanged;
    _invalidate();
  }

  // ── Selection ──────────────────────────────────────────────────────

  void select(String? id) {
    if (id == selectedId) return;
    selectedId = id;
    _invalidate();
  }

  StudioComponent? get selected =>
      selectedId == null ? null : assembly.componentById(selectedId!);

  // ── Snapping ───────────────────────────────────────────────────────

  /// Snaps [v] to the grid when snapping is on (pure — no history).
  double snap(double v) =>
      snapOn ? (v / snapSpacingM).round() * snapSpacingM : v;

  /// World position of the screen centre, snapped — where the palette
  /// drops new components.
  OffsetLike dropAtScreenCenter(double width, double height) {
    final OffsetLike w =
        viewport.screenToWorld(width / 2, height / 2, width, height);
    return OffsetLike(snap(w.dx), snap(w.dy));
  }

  // ── Component operations ───────────────────────────────────────────

  /// Adds a component at world ([xM], [yM]) (already snapped by the
  /// caller). Returns the new id.
  String addComponent(StudioPaletteItem item, double xM, double yM) {
    if (assembly.components.length >= kMaxAssemblyComponents) return '';
    _pushUndo();
    final StudioComponentKind kind = switch (item) {
      StudioPaletteItem.gear => StudioComponentKind.gear,
      StudioPaletteItem.shaft => StudioComponentKind.shaft,
      StudioPaletteItem.bearing => StudioComponentKind.bearing,
      StudioPaletteItem.pulley => StudioComponentKind.pulley,
      StudioPaletteItem.belt => StudioComponentKind.belt,
      StudioPaletteItem.linkage => StudioComponentKind.linkage,
      StudioPaletteItem.motor => StudioComponentKind.motor,
    };
    final String id = _nextId(kind.name);
    final StudioComponent c = StudioComponent(
      id: id,
      kind: kind,
      name: _nextName(kind),
      xM: xM,
      yM: yM,
      rotationRad: 0,
      dims: defaultDimsFor(kind),
    );
    assembly = assembly.copyWith(
      components: <StudioComponent>[...assembly.components, c],
    );
    selectedId = id;
    dirty = true;
    _invalidate();
    return id;
  }

  String _nextId(String prefix) {
    int n = 1;
    while (assembly.components
        .any((StudioComponent c) => c.id == '$prefix$n')) {
      n++;
    }
    return '$prefix$n';
  }

  String _nextName(StudioComponentKind kind) {
    int n = 1;
    String name = '${kind.label} $n';
    while (assembly.components.any((StudioComponent c) => c.name == name)) {
      n++;
      name = '${kind.label} $n';
    }
    return name;
  }

  /// One history entry per drag: capture the pre-gesture document.
  void beginGesture() {
    _gestureBefore = assembly.toJson();
  }

  /// Applies a transient move WITHOUT a new history entry (the gesture
  /// snapshot already captured the pre-drag state).
  void moveTransient(String id, double xM, double yM) {
    final int i =
        assembly.components.indexWhere((StudioComponent c) => c.id == id);
    if (i < 0) return;
    final StudioComponent c = assembly.components[i];
    final double nx = snap(xM);
    final double ny = snap(yM);
    if (c.xM == nx && c.yM == ny) return;
    final List<StudioComponent> next =
        List<StudioComponent>.from(assembly.components);
    next[i] = c.copyWith(xM: nx, yM: ny);
    assembly = assembly.copyWith(components: next);
    dirty = true;
    _invalidate();
  }

  /// Commits the gesture: pushes the captured pre-gesture snapshot to
  /// undo ONLY when something actually changed (a tap adds nothing).
  void endGesture() {
    final Map<String, Object?>? before = _gestureBefore;
    _gestureBefore = null;
    if (before == null) return;
    if (before.toString() == assembly.toJson().toString()) return;
    _undo.add(before);
    if (_undo.length > kMaxHistoryDepth) _undo.removeAt(0);
    _redo.clear();
    _invalidate();
  }

  /// Accessible nudge: move by (dx, dy) metres with one history entry.
  void nudgeSelected(double dx, double dy) {
    final StudioComponent? c = selected;
    if (c == null) return;
    _pushUndo();
    _replaceComponent(
      c.id,
      (StudioComponent s) => s.copyWith(
        xM: snap(s.xM + dx),
        yM: snap(s.yM + dy),
      ),
    );
  }

  /// Rotate by [deltaRad] (button steps), one history entry per press.
  void rotateSelected(double deltaRad) {
    final StudioComponent? c = selected;
    if (c == null) return;
    _pushUndo();
    _replaceComponent(
        c.id,
        (StudioComponent s) =>
            s.copyWith(rotationRad: s.rotationRad + deltaRad));
  }

  void _replaceComponent(
      String id, StudioComponent Function(StudioComponent) f) {
    final List<StudioComponent> next =
        List<StudioComponent>.from(assembly.components);
    final int i = next.indexWhere((StudioComponent s) => s.id == id);
    if (i < 0) return;
    next[i] = f(next[i]);
    assembly = assembly.copyWith(components: next);
    dirty = true;
    _invalidate();
  }

  /// Duplicate the selection, offset by one snap step (or 20 mm when
  /// snapping is off). One history entry.
  String? duplicateSelected() {
    final StudioComponent? c = selected;
    if (c == null || assembly.components.length >= kMaxAssemblyComponents) return null;
    _pushUndo();
    final double off = snapOn ? snapSpacingM : 0.020;
    final String newId = _nextId(c.kind.name);
    final StudioComponent copy = StudioComponent(
      id: newId,
      kind: c.kind,
      name: _nextName(c.kind),
      xM: c.xM + off,
      yM: c.yM + off,
      rotationRad: c.rotationRad,
      dims: c.dims,
      materialRef: c.materialRef,
      catalogRef: c.catalogRef,
      provenance: c.provenance,
    );
    final List<StudioComponent> comps =
        List<StudioComponent>.from(assembly.components)..add(copy);
    assembly = assembly.copyWith(components: comps);
    selectedId = newId;
    dirty = true;
    _invalidate();
    return newId;
  }

  /// Delete the selection AND every constraint touching it — a single
  /// coherent history entry.
  void deleteSelected() {
    final StudioComponent? c = selected;
    if (c == null) return;
    _pushUndo();
    assembly = assembly.copyWith(
      components: assembly.components
          .where((StudioComponent s) => s.id != c.id)
          .toList(),
      constraints: assembly.constraints
          .where((StudioConstraint s) =>
              s.fromComponentId != c.id && s.toComponentId != c.id)
          .toList(),
    );
    selectedId = null;
    dirty = true;
    _invalidate();
  }

  /// Property edit (m72 Apply). Refuses invalid numbers with a reason
  /// and never partially applies.
  String? applyProperties({
    String? name,
    double? xM,
    double? yM,
    double? rotationRad,
    StudioDims? dims,
    String? materialRef,
    bool clearMaterial = false,
    String? catalogRef,
    bool clearCatalog = false,
    String? provenance,
  }) {
    final StudioComponent? c = selected;
    if (c == null) return 'no-selection';
    if (xM != null && !xM.isFinite) return 'position-not-finite';
    if (yM != null && !yM.isFinite) return 'position-not-finite';
    if (rotationRad != null && !rotationRad.isFinite) {
      return 'rotation-not-finite';
    }
    final StudioDims newDims = dims ?? c.dims;
    final String? dimsError =
        MechanicalAssembly.componentDimsError(c.kind, newDims);
    if (dimsError != null) return dimsError;
    _pushUndo();
    _replaceComponent(
      c.id,
      (StudioComponent s) => s.copyWith(
        name: (name != null && name.isNotEmpty) ? name : s.name,
        xM: xM,
        yM: yM,
        rotationRad: rotationRad,
        dims: dims,
        materialRef: materialRef,
        catalogRef: catalogRef,
        provenance: provenance,
        clearMaterial: clearMaterial,
        clearCatalog: clearCatalog,
      ),
    );
    return null;
  }

  // ── Constraints ────────────────────────────────────────────────────

  /// Attempts a connection; returns null on success or the refusal
  /// sentence (nothing is changed on refusal).
  String? connect({
    required StudioConstraintKind kind,
    required String fromComponentId,
    required String fromPortId,
    required String toComponentId,
    required String toPortId,
  }) {
    final ConnectionVerdict v = validateConnection(
      assembly,
      kind: kind,
      fromComponentId: fromComponentId,
      fromPortId: fromPortId,
      toComponentId: toComponentId,
      toPortId: toPortId,
    );
    if (!v.ok) return v.refusal;
    _pushUndo();
    int n = 1;
    while (assembly.constraints
        .any((StudioConstraint s) => s.id == 'con$n')) {
      n++;
    }
    final StudioConstraint con = StudioConstraint(
      id: 'con$n',
      kind: kind,
      fromComponentId: fromComponentId,
      fromPortId: fromPortId,
      toComponentId: toComponentId,
      toPortId: toPortId,
    );
    assembly = assembly.copyWith(
      constraints: <StudioConstraint>[...assembly.constraints, con],
    );
    dirty = true;
    _invalidate();
    return null;
  }

  String? removeConstraint(String constraintId) {
    final bool exists = assembly.constraints
        .any((StudioConstraint s) => s.id == constraintId);
    if (!exists) return 'missing-constraint';
    _pushUndo();
    assembly = assembly.copyWith(
      constraints: assembly.constraints
          .where((StudioConstraint s) => s.id != constraintId)
          .toList(),
    );
    dirty = true;
    _invalidate();
    return null;
  }

  /// Re-ports an existing constraint in ONE history entry: the new
  /// endpoints are validated first and a refusal changes nothing.
  String? reconnectConstraint(
    String constraintId, {
    required String fromPort,
    required String toPort,
    required StudioConstraintKind kind,
  }) {
    final int i = assembly.constraints
        .indexWhere((StudioConstraint s) => s.id == constraintId);
    if (i < 0) return 'missing-constraint';
    final StudioConstraint old = assembly.constraints[i];
    final ConnectionVerdict v = validateConnection(
      assembly.copyWith(
        constraints: assembly.constraints.where((s) => s.id != constraintId).toList(),
      ),
      kind: kind,
      fromComponentId: old.fromComponentId,
      fromPortId: fromPort,
      toComponentId: old.toComponentId,
      toPortId: toPort,
    );
    if (!v.ok) return v.refusal;
    _pushUndo();
    final List<StudioConstraint> next =
        List<StudioConstraint>.from(assembly.constraints);
    next[i] = StudioConstraint(
      id: old.id,
      kind: kind,
      fromComponentId: old.fromComponentId,
      fromPortId: fromPort,
      toComponentId: old.toComponentId,
      toPortId: toPort,
    );
    assembly = assembly.copyWith(constraints: next);
    dirty = true;
    _invalidate();
    return null;
  }

  // ── Viewport / grid (never history) ───────────────────────────────

  void toggleGrid() {
    gridOn = !gridOn;
    _invalidate();
  }

  void toggleSnap() {
    snapOn = !snapOn;
    _invalidate();
  }

  void cycleSnapSpacing() {
    const List<double> steps = <double>[0.001, 0.005, 0.010, 0.025];
    final int i = steps.indexOf(snapSpacingM);
    snapSpacingM = steps[(i + 1) % steps.length];
    _invalidate();
  }

  void zoom(double factor) {
    viewport.zoomBy(factor);
    _invalidate();
  }

  void panBy(double dxPx, double dyPx) {
    viewport.centreX -= dxPx / viewport.scale;
    viewport.centreY += dyPx / viewport.scale;
    _invalidate();
  }

  void fitView(double width, double height) {
    if (assembly.components.isEmpty) {
      viewport.reset();
      _invalidate();
      return;
    }
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final StudioComponent c in assembly.components) {
      double r = boundingRadiusM(c);
      if (c.kind == StudioComponentKind.belt) r = 0.05;
      minX = math.min(minX, c.xM - r);
      maxX = math.max(maxX, c.xM + r);
      minY = math.min(minY, c.yM - r);
      maxY = math.max(maxY, c.yM + r);
    }
    final double cx = (minX + maxX) / 2;
    final double cy = (minY + maxY) / 2;
    final double radius =
        math.max(maxX - minX, maxY - minY) / 2;
    viewport.fit(cx, cy, radius, width, height);
    _invalidate();
  }

  void resetViewport() {
    viewport.reset();
    _invalidate();
  }

  // ── Simulation controls ────────────────────────────────────────────

  void playPause() {
    if (clock.playing) {
      clock.setPlaying(false);
    } else {
      if (simBlockReason != null) return; // stay stopped while blocked
      clock.setPlaying(true);
    }
    _invalidate();
  }

  void singleStep() {
    clock.setPlaying(false);
    clock.singleStep();
    _evaluateBlock();
    _invalidate();
  }

  void resetSimulation() {
    clock.setPlaying(false);
    clock.reset();
    simBlockReason = null;
    _invalidate();
  }

  void setPlayback(double speed) {
    clock.setPlayback(speed);
    _invalidate();
  }

  /// Wall-clock tick from the screen's ticker while playing.
  void tick(double wallSeconds) {
    if (!clock.playing) return;
    clock.advance(wallSeconds);
    _evaluateBlock();
    _invalidate();
  }

  void _evaluateBlock() {
    final KinematicsModel model = kinematics;
    if (!model.supported) {
      clock.setPlaying(false);
      simBlockReason = model.issues
          .where((ValidationIssue i) => i.isBlocking)
          .map((ValidationIssue i) => i.message)
          .join(' ');
      return;
    }
    final MotionFrame frame = frameAt(assembly, model, clock.time);
    if (frame.blocked) {
      clock.setPlaying(false);
      simBlockReason = frame.blockReason ?? 'simulation-stopped';
    } else {
      simBlockReason = null;
    }
  }

  /// Current frame for painters/readouts (pure function of clock.time).
  MotionFrame currentFrame() => frameAt(assembly, kinematics, clock.time);

  void _invalidate() => notifyListeners();
}
