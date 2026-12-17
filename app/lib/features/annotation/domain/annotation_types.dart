/// Drawing/photo annotations for m69 — normalised document coordinates.
///
/// Every point is stored as a fraction of the page size (0..1). Zoom,
/// viewport size and screen resolution therefore cannot move saved
/// geometry: the renderer multiplies by the CURRENT page pixel size at
/// draw time. Calibration records carry their own page size so a
/// document reopened on another device still measures correctly.
library;

import 'dart:convert';

enum AnnotationKind { dimension, text, line, marker, point }

class AnnotPoint {
  const AnnotPoint({required this.x, required this.y});

  /// Normalised (0..1) page coordinates.
  final double x;
  final double y;

  Map<String, Object?> toJson() => <String, Object?>{'x': x, 'y': y};

  factory AnnotPoint.fromJson(Map<String, Object?> j) => AnnotPoint(
        x: (j['x']! as num).toDouble(),
        y: (j['y']! as num).toDouble(),
      );
}

/// One annotation. Union-ish payload in `dataJson` — the kind decides
/// which fields apply; the JSON keeps them all so edits never lose data.
class AnnotationRecord {
  const AnnotationRecord({
    required this.id,
    required this.kind,
    required this.points,
    this.text = '',
    this.measuredM,
    this.calibrated = false,
    this.note = '',
    this.strokeIndex = 0,
  });

  final String id;
  final AnnotationKind kind;

  /// 1 point (marker/point/text anchor), 2 points (dimension/line).
  final List<AnnotPoint> points;
  final String text;

  /// Dimension length in METRES — only present when the document has a
  /// valid calibration at the time the annotation was created. Never a
  /// screen distance.
  final double? measuredM;

  /// True when [measuredM] came from a calibrated measurement (vs a
  /// purely pixel-space annotation the user labelled manually).
  final bool calibrated;
  final String note;
  final int strokeIndex;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.name,
        'points': points.map((AnnotPoint p) => p.toJson()).toList(),
        'text': text,
        'measuredM': measuredM,
        'calibrated': calibrated,
        'note': note,
        'strokeIndex': strokeIndex,
      };

  String encode() => jsonEncode(toJson());

  factory AnnotationRecord.fromJson(Map<String, Object?> j) {
    final String kindName = j['kind']! as String;
    return AnnotationRecord(
      id: j['id']! as String,
      kind: AnnotationKind.values.firstWhere(
        (AnnotationKind k) => k.name == kindName,
        orElse: () => AnnotationKind.marker,
      ),
      points: <AnnotPoint>[
        for (final Object? p in (j['points'] as List<Object?>? ?? const <Object?>[]))
          AnnotPoint.fromJson(p! as Map<String, Object?>),
      ],
      text: (j['text'] ?? '') as String,
      measuredM: (j['measuredM'] as num?)?.toDouble(),
      calibrated: (j['calibrated'] ?? false) as bool,
      note: (j['note'] ?? '') as String,
      strokeIndex: (j['strokeIndex'] as num?)?.toInt() ?? 0,
    );
  }

  factory AnnotationRecord.decode(String source) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('annotation payload is not an object');
    }
    return AnnotationRecord.fromJson(decoded);
  }

  AnnotationRecord copyWith({
    List<AnnotPoint>? points,
    String? text,
    double? measuredM,
    bool? calibrated,
    String? note,
    int? strokeIndex,
  }) =>
      AnnotationRecord(
        id: id,
        kind: kind,
        points: points ?? this.points,
        text: text ?? this.text,
        measuredM: measuredM ?? this.measuredM,
        calibrated: calibrated ?? this.calibrated,
        note: note ?? this.note,
        strokeIndex: strokeIndex ?? this.strokeIndex,
      );
}

/// Session undo/redo — bounded command stack over the annotation list.
/// The stack lives in the editor session; persistence always stores the
/// CURRENT list only (history is a session convenience, not user data).
class AnnotationHistory {
  AnnotationHistory({this.limit = 100});

  final int limit;
  final List<List<AnnotationRecord>> _undo = <List<AnnotationRecord>>[];
  final List<List<AnnotationRecord>> _redo = <List<AnnotationRecord>>[];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void push(List<AnnotationRecord> before) {
    _undo.add(_snapshot(before));
    if (_undo.length > limit) {
      _undo.removeAt(0);
    }
    _redo.clear();
  }

  List<AnnotationRecord>? undo(List<AnnotationRecord> current) {
    if (_undo.isEmpty) {
      return null;
    }
    _redo.add(_snapshot(current));
    return _undo.removeLast();
  }

  List<AnnotationRecord>? redo(List<AnnotationRecord> current) {
    if (_redo.isEmpty) {
      return null;
    }
    _undo.add(_snapshot(current));
    return _redo.removeLast();
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }

  static List<AnnotationRecord> _snapshot(List<AnnotationRecord> src) =>
      List<AnnotationRecord>.from(src);
}
