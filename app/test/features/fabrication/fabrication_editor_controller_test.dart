/// Fabrication editor controller — live generation, bounded undo/redo,
/// stale tracking, and the family switch.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/application/fabrication_editor_controller.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

void main() {
  late ProviderContainer container;
  late FabricationEditorController c;

  FabricationEditorState state() =>
      container.read(fabricationEditorProvider);

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    c = container.read(fabricationEditorProvider.notifier);
  });

  group('defaults and family switching', () {
    test('opens on the first family with a generated pattern', () {
      expect(state().familyId, 'cylinder');
      expect(state().outcome?.design, isNotNull);
      expect(state().design!.validation.status, PatternStatus.valid);
      expect(state().stale, isFalse);
    });

    test('switching families loads that family and clears history', () {
      c.setField('D', '0.3');
      c.generate();
      expect(state().canUndo, isTrue);

      c.selectFamily('flange');
      expect(state().familyId, 'flange');
      expect(state().rawText['OD'], '100');
      expect(state().canUndo, isFalse);
      expect(state().canRedo, isFalse);
      expect(state().design, isNotNull);
    });
  });

  group('live generation and validity', () {
    test('editing a field regenerates the pattern', () {
      final String before = state().design!.designId;
      c.setField('D', '0.35');
      expect(state().design, isNotNull);
      expect(state().design!.designId, isNot(before),
          reason: 'each generation is a fresh design id');
      expect(state().stale, isFalse);
    });

    test('an unparseable field marks the previous pattern stale', () {
      final PatternDesign kept = state().design!;
      c.setField('D', 'abc');
      expect(state().design, isNotNull);
      expect(state().stale, isTrue);
      expect(state().design!.designId, kept.designId,
          reason: 'the last valid pattern is kept, not discarded');
      expect(state().outcome!.issues, isNotEmpty);
    });

    test('invalid quantity and seam cannot produce a current pattern', () {
      c.setQuantity('not a quantity');
      expect(state().stale, isTrue);
      expect(state().outcome!.issues, isNotEmpty);
      c.setQuantity('1');
      c.setSeamField('not a length');
      expect(state().stale, isTrue);
      expect(state().outcome!.issues, isNotEmpty);
      c.setSeamField('-1');
      expect(state().stale, isTrue);
      expect(state().outcome!.issues, isNotEmpty);
    });

    test('an out-of-range value produces field issues, no pattern', () {
      c.setField('D', '-1');
      expect(state().design, isNull);
      expect(state().outcome!.issues.map((ValidationIssue i) => i.field),
          contains('D'));
    });

    test('a square-to-round refusal is kept as a refusal, not a pattern', () {
      c.selectFamily('squareRound');
      expect(state().design, isNull);
      expect(state().outcome!.refusalReason, isNotNull);
      expect(state().outcome!.refusalReason, contains('not generated'));
      // Defaults are valid inputs — the refusal is a capability statement.
      expect(state().outcome!.issues, isEmpty);
    });
  });

  group('undo and redo (committed snapshots only)', () {
    test('typing alone does not create undo points', () {
      c.setField('L', '0.4');
      c.setField('L', '0.45');
      expect(state().canUndo, isFalse);
    });

    test('generate commits one snapshot; undo restores the text', () {
      c.setField('L', '0.4');
      c.generate();
      expect(state().canUndo, isTrue);
      expect(state().rawText['L'], '0.4');

      c.undo();
      expect(state().rawText['L'], '200'); // the default (mm)
      expect(state().canRedo, isTrue);

      c.redo();
      expect(state().rawText['L'], '0.4');
      expect(state().canUndo, isTrue);
    });

    test('history is bounded at 20 committed states', () {
      for (int i = 0; i < 25; i++) {
        c.setField('L', '${0.1 + i}');
        c.generate();
      }
      expect(state().canUndo, isTrue);
      int steps = 0;
      while (state().canUndo && steps < 100) {
        c.undo();
        steps++;
      }
      expect(steps, 20, reason: 'older snapshots were dropped, not kept');
    });

    test('a new commit clears the redo stack', () {
      c.setField('L', '0.4');
      c.generate();
      c.undo();
      expect(state().canRedo, isTrue);
      c.setField('L', '0.9');
      c.generate();
      expect(state().canRedo, isFalse);
    });
  });

  group('unit system', () {
    test('switching to inches converts the same pattern dimensions', () {
      // D = 100 mm = 0.1 m.
      final double beforeM = state().design!.canonicalDims['D']!;
      expect(beforeM, closeTo(0.1, 1e-12));

      c.setUnitSystem('in');
      // 100 (now interpreted as inches) = 2.54 m.
      final double afterM = state().design!.canonicalDims['D']!;
      expect(afterM, closeTo(2.54, 1e-12));
      expect(state().unitSystem, 'in');
    });
  });

  group('allowances', () {
    test('F01 seam form field feeds the allowance set', () {
      c.setSeamField('5'); // 5 mm
      expect(state().design, isNotNull);
      expect(state().allowances.seamEnabled, isFalse,
          reason: 'the form field is not m44 state');
      // The engine folds the form-field seam into the design's allowances:
      expect(state().design!.allowances.seamEnabled, isTrue);
      expect(state().design!.allowances.seamOverlapM, closeTo(0.005, 1e-12));
      // Development width = pi*D + 5 mm once (D = 100 mm).
      final double expectedWidth = 3.141592653589793 * 0.1 + 0.005;
      expect(state().design!.pieces.first.bbox.maxX - state().design!.pieces.first.bbox.minX,
          closeTo(expectedWidth, 1e-12));
    });
  });
}
