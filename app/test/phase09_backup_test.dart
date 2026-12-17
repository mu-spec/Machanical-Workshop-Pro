import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/backup/domain/backup_format.dart';
import 'phase09_engine_and_document_test.dart' as fixture;

void main() {
  test('v9 backup accepts valid document and rejects corrupt assembly payload', () {
    final date = DateTime.utc(2026, 1, 1);
    BackupMechanicalAssembly row(String json) => BackupMechanicalAssembly(
      id: 'fixture', projectId: null, name: 'Test', revision: 1,
      documentJson: json, createdAt: date, updatedAt: date);
    Map<String, Object?> document(String json) => BackupFormat.build(
      projects: [], settings: null, createdAt: date,
      mechanicalAssemblies: [row(json)]);
    final good = document(jsonEncode(fixture.fixture().toJson()));
    expect(BackupFormat.parseDocument(good).mechanicalAssemblyCount, 1);
    final bad = document('{"formatVersion":1,"engineVersion":"studio-kinematics-1"}');
    expect(() => BackupFormat.parseDocument(bad), throwsA(isA<BackupFormatException>()));
  });
}
