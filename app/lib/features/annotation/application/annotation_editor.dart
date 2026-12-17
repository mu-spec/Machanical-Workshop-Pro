/// m69 annotation editor session: page rasters, tool state, annotation
/// list with undo/redo, and calibrated measurement in NORMALISED
/// document coordinates (viewport-independent by construction).
///
/// The editor never touches the original file — imports are copied or
/// read from a picker path; exports are separate files. Measurement
/// only answers through a valid [CalibrationRecord]; without one the
/// dimension tool records a labelled manual annotation instead of a
/// fake number.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../domain/annotation_types.dart';
import '../domain/calibration.dart';

enum EditorTool { select, dimension, text, line, marker, calibrate }

enum PageSourceKind { pdf, image }

class AnnotationEditor extends ChangeNotifier {
  AnnotationEditor();

  PageSourceKind kind = PageSourceKind.pdf;
  int pageCount = 1;
  int currentPage = 1;
  double pageWidthPt = 1;
  double pageHeightPt = 1;
  Uint8List? pageImageBytes;
  String originalPath = '';
  String originalName = '';

  final List<AnnotationRecord> annotations = <AnnotationRecord>[];
  final AnnotationHistory history = AnnotationHistory();
  CalibrationRecord? calibration;

  EditorTool tool = EditorTool.select;
  final List<AnnotPoint> pending = <AnnotPoint>[];
  int? selectedAnnotation;
  String? pendingText;
  double zoom = 1;
  Offset pan = Offset.zero;
  bool dirty = false;

  void reset() {
    annotations.clear();
    history.clear();
    calibration = null;
    pending.clear();
    selectedAnnotation = null;
    pendingText = null;
    zoom = 1;
    pan = Offset.zero;
    dirty = false;
    notifyListeners();
  }

  // ── page ───────────────────────────────────────────────────────────

  void setPageInfo({
    required PageSourceKind kind,
    required int pageCount,
    required double widthPt,
    required double heightPt,
    required String originalPath,
    required String originalName,
  }) {
    this.kind = kind;
    this.pageCount = pageCount < 1 ? 1 : pageCount;
    currentPage = 1;
    pageWidthPt = widthPt > 0 ? widthPt : 1;
    pageHeightPt = heightPt > 0 ? heightPt : 1;
    this.originalPath = originalPath;
    this.originalName = originalName;
    notifyListeners();
  }

  void setPageRaster(Uint8List bytes) {
    pageImageBytes = bytes;
    notifyListeners();
  }

  bool get canGoNextPage => currentPage < pageCount;
  bool get canGoPrevPage => currentPage > 1;

  void nextPage() {
    if (canGoNextPage) {
      currentPage += 1;
      pending.clear();
      notifyListeners();
    }
  }

  void prevPage() {
    if (canGoPrevPage) {
      currentPage -= 1;
      pending.clear();
      notifyListeners();
    }
  }

  // ── tools ──────────────────────────────────────────────────────────

  void setTool(EditorTool t) {
    tool = t;
    pending.clear();
    pendingText = null;
    notifyListeners();
  }

  void setZoom(double z, Offset p) {
    zoom = z.clamp(1.0, 6.0);
    pan = p;
    notifyListeners();
  }

  // ── taps ───────────────────────────────────────────────────────────

  /// One tap on the page (normalised0..1 coordinates). Behaviour
  /// depends on the active tool; returns the prompt the UI should show.
  String tap(double nx, double ny) {
    final AnnotPoint p = AnnotPoint(x: _clamp01(nx), y: _clamp01(ny));
    switch (tool) {
      case EditorTool.select:
        _selectAt(p);
        return '';
      case EditorTool.marker:
        _commit(AnnotationRecord(
          id: _newId(),
          kind: AnnotationKind.marker,
          points: <AnnotPoint>[p],
          text: 'Point',
        ));
        return '';
      case EditorTool.line:
        pending.add(p);
        if (pending.length == 2) {
          _commit(AnnotationRecord(
            id: _newId(),
            kind: AnnotationKind.line,
            points: List<AnnotPoint>.from(pending),
          ));
          pending.clear();
          return '';
        }
        return 'Tap the line end';
      case EditorTool.dimension:
        pending.add(p);
        if (pending.length == 2) {
          final double? metres = measureBetween(pending[0], pending[1]);
          final bool calibrated = calibration != null && metres != null;
          _commit(AnnotationRecord(
            id: _newId(),
            kind: AnnotationKind.dimension,
            points: List<AnnotPoint>.from(pending),
            measuredM: metres,
            calibrated: calibrated,
            text: calibrated ? '' : 'manual',
            note: calibrated
                ? 'Calibrated estimate'
                : 'Uncalibrated — add a reference length for real units',
          ));
          pending.clear();
          return calibrated
              ? ''
              : 'No calibration yet — this dimension is uncalibrated';
        }
        return 'Tap the second point';
      case EditorTool.text:
        pendingText = '';
        notifyListeners();
        return 'text';
      case EditorTool.calibrate:
        pending.add(p);
        if (calibration?.method == CalibrationMethod.homographyQuad) {
          if (pending.length == 4) {
            return 'quad';
          }
          return 'Corner ${pending.length} of4';
        }
        if (pending.length == 2) {
          return 'segment';
        }
        return 'Reference point ${pending.length} of2';
    }
  }

  void cancelPending() {
    pending.clear();
    pendingText = null;
    notifyListeners();
  }

  // ── measurement ────────────────────────────────────────────────────

  /// Point-to-point distance in METRES through the current
  /// calibration, or null when uncalibrated / invalid. Screen pixels
  /// never appear in this path.
  double? measureBetween(AnnotPoint a, AnnotPoint b) {
    final CalibrationRecord? c = calibration;
    if (c == null) {
      return null;
    }
    final List<double>? wa =
        c.pageToMetres(a.x * pageWidthPt, a.y * pageHeightPt);
    final List<double>? wb =
        c.pageToMetres(b.x * pageWidthPt, b.y * pageHeightPt);
    if (wa == null || wb == null) {
      return null;
    }
    final double dx = wa[0] - wb[0];
    final double dy = wa[1] - wb[1];
    return math.sqrt(dx * dx + dy * dy);
  }

  String? applyUniformCalibration({
    required double lengthM,
    required String description,
  }) {
    final CalibrationResult r = const CalibrationService().calibrateUniform(
      pageWidthPt: pageWidthPt,
      pageHeightPt: pageHeightPt,
      p1: pending.isNotEmpty
          ? <double>[pending[0].x * pageWidthPt, pending[0].y * pageHeightPt]
          : const <double>[0, 0],
      p2: pending.length > 1
          ? <double>[pending[1].x * pageWidthPt, pending[1].y * pageHeightPt]
          : const <double>[0, 0],
      lengthM: lengthM,
      referenceDescription: description,
    );
    if (!r.ok) {
      return r.issues.map((CalibrationIssue i) => i.message).join('\n');
    }
    calibration = r.record;
    pending.clear();
    dirty = true;
    notifyListeners();
    return null;
  }

  String? applyQuadCalibration({
    required double worldWidthM,
    required double worldHeightM,
    required String description,
  }) {
    if (pending.length != 4) {
      return 'Tap all four corners first.';
    }
    final CalibrationResult r = const CalibrationService().calibrateQuad(
      pageWidthPt: pageWidthPt,
      pageHeightPt: pageHeightPt,
      corners: <List<double>>[
        for (final AnnotPoint p in pending)
          <double>[p.x * pageWidthPt, p.y * pageHeightPt],
      ],
      worldWidthM: worldWidthM,
      worldHeightM: worldHeightM,
      referenceDescription: description,
    );
    if (!r.ok) {
      return r.issues.map((CalibrationIssue i) => i.message).join('\n');
    }
    calibration = r.record;
    pending.clear();
    dirty = true;
    notifyListeners();
    return null;
  }

  // ── annotation CRUD ────────────────────────────────────────────────

  void addText(String text, AnnotPoint at) {
    if (text.trim().isEmpty) {
      pendingText = null;
      notifyListeners();
      return;
    }
    _commit(AnnotationRecord(
      id: _newId(),
      kind: AnnotationKind.text,
      points: <AnnotPoint>[at],
      text: text.trim(),
    ));
    pendingText = null;
  }

  void deleteSelected() {
    final int? id = selectedAnnotation;
    if (id == null) {
      return;
    }
    history.push(List<AnnotationRecord>.from(annotations));
    annotations.removeWhere((AnnotationRecord a) => a.id == _idAt(id));
    selectedAnnotation = null;
    dirty = true;
    notifyListeners();
  }

  void _selectAt(AnnotPoint p) {
    int? best;
    double bestD = 0.03; // hit radius in normalised units
    for (final AnnotationRecord a in annotations) {
      for (final AnnotPoint q in a.points) {
        final double d = (q.x - p.x).abs() + (q.y - p.y).abs();
        if (d < bestD) {
          bestD = d;
          best = annotations.indexOf(a);
        }
      }
    }
    selectedAnnotation = best;
    notifyListeners();
  }

  String _idAt(int index) => annotations[index].id;

  void moveSelected(AnnotPoint to) {
    final int? idx = selectedAnnotation;
    if (idx == null || idx >= annotations.length) {
      return;
    }
    final AnnotationRecord a = annotations[idx];
    if (a.points.isEmpty) {
      return;
    }
    history.push(List<AnnotationRecord>.from(annotations));
    // Move relative to the first point (drag semantics).
    final double dx = to.x - a.points.first.x;
    final double dy = to.y - a.points.first.y;
    final List<AnnotPoint> moved = <AnnotPoint>[
      for (final AnnotPoint q in a.points)
        AnnotPoint(x: _clamp01(q.x + dx), y: _clamp01(q.y + dy)),
    ];
    annotations[idx] = a.copyWith(points: moved);
    dirty = true;
    notifyListeners();
  }

  void _commit(AnnotationRecord record) {
    history.push(List<AnnotationRecord>.from(annotations));
    annotations.add(record);
    dirty = true;
    notifyListeners();
  }

  bool undo() {
    final List<AnnotationRecord>? prev = history.undo(annotations);
    if (prev == null) {
      return false;
    }
    annotations
      ..clear()
      ..addAll(prev);
    selectedAnnotation = null;
    dirty = true;
    notifyListeners();
    return true;
  }

  bool redo() {
    final List<AnnotationRecord>? next = history.redo(annotations);
    if (next == null) {
      return false;
    }
    annotations
      ..clear()
      ..addAll(next);
    selectedAnnotation = null;
    dirty = true;
    notifyListeners();
    return true;
  }

  // ── persistence payload ────────────────────────────────────────────

  String encodeAnnotations() =>
      '[${annotations.map((AnnotationRecord a) => a.encode()).join(',')}]';

  List<AnnotationRecord> decodeAnnotations(String raw) {
    final Object? decoded = _jsonDecodeList(raw);
    final List<AnnotationRecord> out = <AnnotationRecord>[];
    if (decoded == null) {
      return out;
    }
    for (final Object? item in decoded as List<Object?>) {
      if (item is Map<String, Object?>) {
        out.add(AnnotationRecord.fromJson(item));
      }
    }
    return out;
  }

  void loadAnnotations(List<AnnotationRecord> records) {
    annotations
      ..clear()
      ..addAll(records);
    history.clear();
    selectedAnnotation = null;
    dirty = false;
    notifyListeners();
  }

  String? encodeCalibration() =>
      calibration == null ? null : _jsonEncode(calibration!.toJson());

  void loadCalibration(String? raw) {
    if (raw == null || raw.isEmpty) {
      calibration = null;
      return;
    }
    final Object? decoded = _jsonDecode(raw);
    if (decoded is Map<String, Object?>) {
      calibration = CalibrationRecord.fromJson(decoded);
    }
  }

  static double _clamp01(double v) =>
      v < 0 ? 0.0 : (v > 1 ? 1.0 : v);

  static int _idCounter = 0;
  static String _newId() => 'a${DateTime.now().microsecondsSinceEpoch}'
      '${_idCounter++}';

  static Object? _jsonDecode(String s) => jsonDecode(s);
  static String _jsonEncode(Object? o) => jsonEncode(o);
  static Object? _jsonDecodeList(String s) => jsonDecode(s);
}
