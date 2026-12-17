/// CSV import/export tests. Not executed in the authoring workspace
/// (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/csv_io.dart';

void main() {
  group('parsePiecesCsv (1D)', () {
    test('documented template parses with mm units', () {
      const String text = 'label,length,quantity\n'
          'Riser,600,4\n'
          'Brace,1250.5,2\n';
      final CsvImportResult r =
          parsePiecesCsv(text, mode: CutMode.cut1d, unit: 'mm');
      expect(r.errors, isEmpty);
      expect(r.rows, hasLength(2));
      expect(r.rows[0].label, 'Riser');
      expect(r.rows[0].lengthM, closeTo(0.6, 1e-12));
      expect(r.rows[0].quantity, 4);
      expect(r.rows[1].lengthM, closeTo(1.2505, 1e-12));
    });

    test('inches convert to metres', () {
      const String text = 'label,length,quantity\nPin,10,1\n';
      final CsvImportResult r =
          parsePiecesCsv(text, mode: CutMode.cut1d, unit: 'in');
      expect(r.errors, isEmpty);
      expect(r.rows.single.lengthM, closeTo(0.254, 1e-12));
    });

    test('missing required column is a file-level error, not silent drop',
        () {
      const String text = 'label,width\nA,100\n';
      final CsvImportResult r =
          parsePiecesCsv(text, mode: CutMode.cut1d);
      expect(r.ok, isFalse);
      expect(r.errors.first.message, contains('label, length, quantity'));
      expect(r.rows, isEmpty);
    });

    test('row errors carry line numbers and the good rows still show',
        () {
      const String text = 'label,length,quantity\n'
          'Good,500,2\n'
          'Bad,-5,1\n'
          'Worse,abc,0\n';
      final CsvImportResult r =
          parsePiecesCsv(text, mode: CutMode.cut1d);
      expect(r.ok, isFalse);
      expect(r.rows.map((PieceCsvRow r2) => r2.line), contains(2));
      final List<int> errorLines =
          r.errors.map((CsvRowError e) => e.line).toList();
      expect(errorLines, containsAll(<int>[3, 4]));
    });

    test('duplicate and unknown columns are refused with the reason', () {
      const String text = 'label,length,length,quantity,nope\n'
          'A,1,1,1,x\n';
      final CsvImportResult r =
          parsePiecesCsv(text, mode: CutMode.cut1d);
      expect(r.ok, isFalse);
      expect(r.errors.map((CsvRowError e) => e.message).join(' '),
          contains('Duplicate'));
      expect(
          r.errors.map((CsvRowError e) => e.message).join(' '),
          contains('Unknown column "nope"'));
    });

    test('2D template accepts rotation and grain columns', () {
      const String text =
          'label,width,height,quantity,rotation,grain\n'
          'Panel,800,600,3,restricted,yes\n';
      final CsvImportResult r =
          parsePiecesCsv(text, mode: CutMode.cut2d, unit: 'mm');
      expect(r.errors, isEmpty);
      expect(r.rows.single.widthM, closeTo(0.8, 1e-12));
      expect(r.rows.single.heightM, closeTo(0.6, 1e-12));
      expect(r.rows.single.allowRotation, isFalse);
      expect(r.rows.single.grainSensitive, isTrue);
    });

    test('oversized input is refused before parsing', () {
      final String big = 'label,length,quantity\n' + 'A,1,1\n' * 50000;
      final CsvImportResult r =
          parsePiecesCsv(big, mode: CutMode.cut1d);
      expect(r.ok, isFalse);
      expect(r.errors.first.message, contains('256 KB'));
    });

    test('byte limit counts UTF-8 rather than UTF-16 characters', () {
      final String big = 'label,length,quantity\n' + 'é' * 140000;
      final CsvImportResult r = parsePiecesCsv(big, mode: CutMode.cut1d);
      expect(r.ok, isFalse);
      expect(r.errors.first.message, contains('256 KB'));
    });

    test('empty input yields no rows and no errors (nothing to apply)',
        () {
      final CsvImportResult r = parsePiecesCsv('', mode: CutMode.cut1d);
      expect(r.rows, isEmpty);
      expect(r.errors, isEmpty);
    });
  });

  group('planToCsv', () {
    test('exports placements, offcuts, metrics and material rows', () {
      final CutJobInput input = CutJobInput(
        name: 'Export fixture',
        mode: CutMode.cut1d,
        constraints: const CutConstraints(
          trimM: 0,
          kerfM: 0.005,
          minOffcutM: 0.1,
          rotationAllowed: false,
          guillotine: true,
          grainMarked: false,
        ),
        stocks: <StockSpec>[
          const StockSpec(
            id: 'b1',
            label: 'Bar',
            kind: StockKind.bar,
            lengthM: 6.0,
            quantity: 1,
            unitCost: 100,
            currency: 'PKR',
          ),
        ],
        pieces: <PieceSpec>[
          const PieceSpec(
              id: 'p1', label: 'Riser', lengthM: 1.0, quantity: 2),
        ],
        units: 'mm',
      );
      const CutPlanResult plan = CutPlanResult(
        mode: CutMode.cut1d,
        strategy: 'ffd',
        solverVersion: kCutSolverVersion,
        placements: <PiecePlacement>[
          PiecePlacement(
            pieceId: 'p1',
            label: 'Riser',
            stockSpecId: 'b1',
            stockOrdinal: 0,
            xM: 0.0,
            yM: 0,
            wM: 1.0,
            hM: 0,
            sequenceIndex: 1,
            requestIndex: 0,
          ),
          PiecePlacement(
            pieceId: 'p1',
            label: 'Riser',
            stockSpecId: 'b1',
            stockOrdinal: 0,
            xM: 1.005,
            yM: 0,
            wM: 1.0,
            hM: 0,
            sequenceIndex: 2,
            requestIndex: 0,
          ),
        ],
        offcuts: <OffcutRecord>[
          OffcutRecord(
            stockSpecId: 'b1',
            stockOrdinal: 0,
            xM: 2.01,
            yM: 0,
            wM: 3.985,
            hM: 0,
          ),
        ],
        cutSteps: <CutStep>[],
        unplaced: <UnplacedPiece>[],
        metrics: PlanMetrics(
          usedStockCount: 1,
          usedStockM: 6.0,
          partsM: 2.0,
          kerfLossM: 0.01,
          trimLossM: 0,
          nonReusableWasteM: 0,
          reusableOffcutM: 3.985,
          untouchedStockM: 0,
          untouchedStockCount: 0,
          unplacedCount: 0,
          utilization: 2.0 / 6.0,
          wasteFraction: 0.01 / 6.0,
          offcutCount: 1,
          estimatedCost: 100,
          currency: 'PKR',
        ),
        complete: true,
        limitations: <String>['fixture'],
        conservationError: 0,
      );
      final String csv = planToCsv(input, plan);
      expect(csv, contains('section,stock,ordinal'));
      expect(csv, contains('placement,b1,0,p1,Riser'));
      expect(csv, contains('offcut,b1,0'));
      expect(csv, contains('metric,utilization'));
      expect(csv, contains('material,stock_label'));
      expect(csv, contains('PKR'));
    });
  });
}
