/// Plan exports for irregular nesting: CSV carries the real outline in
/// plan coordinates, DXF writes millimetre LWPOLYLINEs with units, and
/// the PDF builder emits a genuine %PDF document whose layout section
/// draws polygon outlines (not rectangles).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_pdf_writer.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/csv_io.dart';
import 'package:mwp_workshop/features/cutting/domain/plan_dxf.dart';
import 'package:mwp_workshop/features/cutting/domain/solver_polygon.dart';

void main() {
  final CutJobInput job = CutJobInput(
    mode: CutMode.cutPolygon,
    stocks: const <StockSpec>[
      StockSpec(
        id: 'sheet-1',
        label: 'Sheet A',
        kind: StockKind.sheet,
        widthM: 0.5,
        heightM: 0.5,
        quantity: 1,
      ),
    ],
    pieces: <PieceSpec>[
      PieceSpec(
        id: 'tri',
        label: 'Tri',
        lengthM: 0,
        widthM: 0.1,
        heightM: 0.1,
        quantity: 2,
        allowRotation: true,
        polygon: <double>[0, 0, 0.1, 0, 0.05, 0.1],
      ),
    ],
    constraints: const CutConstraints(
      kerfM: 0.002,
      trimM: 0.01,
      minOffcutM: 0.01,
      guillotine: false,
      rotationAllowed: true,
      grainMarked: false,
      spacingM: 0.004,
    ),
    name: 'export-test',
  );
  final CutPlanResult plan = solvePolygon(job)!;

  group('CSV', () {
    test('labels the mode Polygon and carries outline coordinates', () {
      final String csv = planToCsv(job, plan);
      expect(csv, contains('Polygon'));
      expect(csv, contains('outline_mm'));
      expect(csv, contains('rotation_deg'));
      // At least one placement row with a semicolon-separated outline.
      final List<String> lines =
          csv.split('\n').where((String l) => l.startsWith('placement,')).toList();
      expect(lines, isNotEmpty);
      expect(lines.first, contains(';'),
          reason: 'real x,y vertices travel with the plan');
      expect(lines.first, anyOf(contains(',yes,'), contains(',no,')));
    });

    test('kerf and trim are disclosed in the header', () {
      final String csv = planToCsv(job, plan);
      expect(csv, contains('kerf 0.002'));
      expect(csv, contains('trim 0.01'));
      expect(csv, contains('solver v${plan.solverVersion}'));
    });
  });

  group('DXF', () {
    test('emits AC1015 with millimetre units and closed polylines', () {
      final String dxf = planToDxf(job, plan);
      expect(dxf, contains('AC1015'));
      expect(dxf, contains('\$INSUNITS'));
      expect(dxf, contains('LWPOLYLINE'));
      expect(dxf, contains('EOF'));
      // Layer set includes STOCK and CUT.
      expect(dxf, contains('STOCK'));
      expect(dxf, contains('CUT'));
      // Triangle piece →3-vertex closed polyline (70 =1).
      expect(RegExp(r'\n70\n1\n').hasMatch(dxf), isTrue);
      // Coordinates are millimetres: a500 mm sheet appears as 500.
      expect(dxf, contains('\n500\n'));
    });

    test('unplaced pieces are disclosed, not hidden', () {
      final CutJobInput big = CutJobInput(
        mode: CutMode.cutPolygon,
        stocks: job.stocks,
        pieces: <PieceSpec>[
          PieceSpec(
            id: 'huge',
            label: 'Huge',
            lengthM: 0,
            widthM: 9,
            heightM: 9,
            quantity: 1,
            allowRotation: true,
            polygon: <double>[0, 0, 9, 0, 9, 9, 0, 9],
          ),
        ],
        constraints: job.constraints,
        name: 'big',
      );
      final CutPlanResult? p2 = solvePolygon(big);
      expect(p2, isNotNull);
      final String dxf = planToDxf(big, p2!);
      expect(dxf, contains('NOT PLACED'));
      expect(dxf, contains('huge'));
    });
  });

  group('PDF', () {
    test('builds a real PDF containing the plan', () async {
      final Uint8List bytes = buildCutPdf(job, plan,
          validatedBy: 'phase08 test');
      expect(bytes.length, greaterThan(500));
      final String head = String.fromCharCodes(bytes.take(8));
      expect(head, startsWith('%PDF'),
          reason: 'a genuine PDF document, not a renamed text file');
      final String all = String.fromCharCodes(bytes);
      expect(all, contains('Irregular polygon nesting'));
      expect(all, contains('Sheet A'));
    });
  });
}
