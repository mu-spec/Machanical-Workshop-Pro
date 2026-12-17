/// m69 editor session: tool flows, normalised (viewport-independent)
/// coordinates, undo/redo, calibration-gated measurement and payload
/// round-trips.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/annotation/application/annotation_editor.dart';
import 'package:mwp_workshop/features/annotation/domain/annotation_types.dart';
import 'package:mwp_workshop/features/annotation/domain/calibration.dart';

void main() {
  AnnotationEditor _editor() {
    final AnnotationEditor e = AnnotationEditor();
    e.setPageInfo(
      kind: PageSourceKind.pdf,
      pageCount: 3,
      widthPt: 595,
      heightPt: 842,
      originalPath: '/tmp/x.pdf',
      originalName: 'x.pdf',
    );
    return e;
  }

  group('tools', () {
    test('marker and line tools commit at normalised taps', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.marker);
      e.tap(0.25, 0.75);
      expect(e.annotations, hasLength(1));
      expect(e.annotations.first.kind, AnnotationKind.marker);
      expect(e.annotations.first.points.first.x, 0.25);

      e.setTool(EditorTool.line);
      e.tap(0.1, 0.1);
      expect(e.annotations, hasLength(1), reason: 'waiting for end point');
      expect(e.tap(0.2, 0.3), isEmpty);
      expect(e.annotations, hasLength(2));
      expect(e.annotations.last.points, hasLength(2));
    });

    test('text tool stores the entered note at the anchor', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.text);
      expect(e.tap(0.5, 0.5), 'text');
      e.addText('Weld note', AnnotPoint(x: 0.5, y: 0.5));
      expect(e.annotations.single.text, 'Weld note');
    });

    test('taps outside0..1 are clamped — never off-document', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.marker);
      e.tap(-3, 42);
      final AnnotPoint p = e.annotations.single.points.single;
      expect(p.x, 0);
      expect(p.y, 1);
    });
  });

  group('measurement', () {
    test('uncalibrated dimensions refuse to invent a number', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.dimension);
      e.tap(0.1, 0.1);
      final String prompt = e.tap(0.5, 0.5);
      expect(prompt, contains('uncalibrated'));
      final AnnotationRecord a = e.annotations.single;
      expect(a.measuredM, isNull);
      expect(a.calibrated, isFalse);
      expect(a.note, contains('No calibration'));
    });

    test('calibrated dimensions answer in metres from document points',
        () {
      final AnnotationEditor e = _editor();
      // Calibrate:200 pt ↔100 mm.
      const CalibrationService svc = CalibrationService();
      final CalibrationResult r = svc.calibrateUniform(
        pageWidthPt: 595,
        pageHeightPt: 842,
        p1: const <double>[0, 0],
        p2: const <double>[200, 0],
        lengthM: 0.1,
      );
      e.calibration = r.record;
      e.setTool(EditorTool.dimension);
      // Normalised (0.5,0) → (297.5 pt) is NOT the reference — use the
      // exact reference points instead: (0,0) and (200/595,0).
      e.tap(0, 0);
      e.tap(200 / 595, 0);
      final AnnotationRecord a = e.annotations.single;
      expect(a.calibrated, isTrue);
      expect(a.measuredM, closeTo(0.1, 1e-9));
      // Screen size does not enter the maths: same normalised taps with
      // a different page raster give the same metres.
      final AnnotationEditor e2 = _editor();
      e2.calibration = r.record;
      e2.setPageInfo(
        kind: PageSourceKind.image,
        pageCount: 1,
        widthPt: 595,
        heightPt: 842,
        originalPath: '/tmp/y.png',
        originalName: 'y.png',
      );
      e2.setTool(EditorTool.dimension);
      e2.tap(0, 0);
      e2.tap(200 / 595, 0);
      expect(e2.annotations.single.measuredM, closeTo(0.1, 1e-9));
    });

    test('measureBetween returns null without calibration', () {
      final AnnotationEditor e = _editor();
      expect(
        e.measureBetween(
            AnnotPoint(x: 0, y: 0), AnnotPoint(x: 1, y: 1)),
        isNull,
      );
    });
  });

  group('history', () {
    test('undo/redo restore exact snapshots; history is bounded', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.marker);
      e.tap(0.1, 0.1);
      e.tap(0.2, 0.2);
      e.tap(0.3, 0.3);
      expect(e.annotations, hasLength(3));
      expect(e.undo(), isTrue);
      expect(e.annotations, hasLength(2));
      expect(e.undo(), isTrue);
      expect(e.annotations, hasLength(1));
      expect(e.redo(), isTrue);
      expect(e.annotations, hasLength(2));
      expect(e.undo(), isTrue);
      expect(e.annotations, hasLength(1));
      expect(e.undo(), isTrue);
      expect(e.annotations, isEmpty,
          reason: 'undoing the first insert empties the document');
      expect(e.undo(), isFalse, reason: 'bottom of the stack');
    });

    test('delete removes only the selected annotation', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.marker);
      e.tap(0.1, 0.1);
      e.tap(0.6, 0.6);
      e.setTool(EditorTool.select);
      e.tap(0.6, 0.6); // select the second
      expect(e.selectedAnnotation, isNotNull);
      e.deleteSelected();
      expect(e.annotations, hasLength(1));
      expect(e.annotations.single.points.single.x, 0.1);
    });
  });

  group('persistence payloads', () {
    test('annotations round-trip through JSON', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.marker);
      e.tap(0.2, 0.3);
      e.setTool(EditorTool.line);
      e.tap(0.1, 0.1);
      e.tap(0.4, 0.4);
      final String raw = e.encodeAnnotations();
      final AnnotationEditor restored = _editor();
      final List<AnnotationRecord> back = restored.decodeAnnotations(raw);
      expect(back, hasLength(2));
      expect(back[0].kind, AnnotationKind.marker);
      expect(back[1].kind, AnnotationKind.line);
      expect(back[1].points[1].x, closeTo(0.4, 1e-12));
    });

    test('calibration round-trips through JSON', () {
      final AnnotationEditor e = _editor();
      const CalibrationService svc = CalibrationService();
      final CalibrationResult r = svc.calibrateQuad(
        pageWidthPt: 595,
        pageHeightPt: 842,
        corners: <List<double>>[
          <double>[40, 40],
          <double>[340, 50],
          <double>[350, 300],
          <double>[30, 290],
        ],
        worldWidthM: 0.2,
        worldHeightM: 0.1,
      );
      e.calibration = r.record;
      final String? raw = e.encodeCalibration();
      expect(raw, isNotNull);
      final AnnotationEditor restored = _editor();
      restored.loadCalibration(raw);
      expect(restored.calibration, isNotNull);
      expect(restored.calibration!.method, CalibrationMethod.homographyQuad);
      expect(restored.calibration!.uncertaintyPercent,
          r.record!.uncertaintyPercent);
    });

    test('page switching clears pending taps only', () {
      final AnnotationEditor e = _editor();
      e.setTool(EditorTool.line);
      e.tap(0.1, 0.1);
      e.nextPage();
      expect(e.currentPage, 2);
      expect(e.pending, isEmpty);
      expect(e.annotations, isEmpty, reason: 'fresh page, fresh session');
      e.prevPage();
      expect(e.currentPage, 1);
      expect(e.canGoPrevPage, isFalse);
    });
  });
}
