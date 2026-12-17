import 'package:flutter_test/flutter_test.dart';
import '../lib/features/studio/application/studio_controller.dart';
import '../lib/features/studio/domain/bom.dart';
import '../lib/features/studio/domain/studio_types.dart';

void main() {
  test('zoom does not alter document geometry and undo restores a delete', () {
    final c = StudioController();
    final id = c.addComponent(StudioPaletteItem.gear, 0.05, 0.02);
    final before = c.assembly.toJson().toString();
    c.zoom(2);
    expect(c.assembly.toJson().toString(), before);
    c.select(id);
    c.deleteSelected();
    expect(c.assembly.components, isEmpty);
    c.undo();
    expect(c.assembly.componentById(id), isNotNull);
    c.dispose();
  });
  test('identical generic gears group into a BOM quantity', () {
    final c = StudioController();
    c.addComponent(StudioPaletteItem.gear, 0, 0);
    c.addComponent(StudioPaletteItem.gear, 0.1, 0);
    final rows = buildBom(c.assembly);
    expect(rows.length, 1);
    expect(rows.single.quantity, 2);
    c.dispose();
  });
  test('history bounded; animation does not add snapshots', () {
    final c = StudioController();
    c.addComponent(StudioPaletteItem.gear, 0, 0);
    for (var i = 0; i < kMaxHistoryDepth + 10; i++) {
      c.rename('Assembly $i');
    }
    for (var i = 0; i < kMaxHistoryDepth; i++) { c.undo(); }
    expect(c.canUndo, isFalse);
    c.resetSimulation();
    c.singleStep();
    expect(c.canUndo, isFalse);
    c.dispose();
  });
}
