/// Machines CRUD/search/archive against real in-memory SQLite through the
/// app's own repository — asset-id uniqueness is enforced, archive is
/// soft, search is bounded LIKE.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/machine_doctor/data/machine_doctor_repository.dart';

void main() {
  late AppDatabase db;
  late DriftMachineDoctorRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = DriftMachineDoctorRepository(db);
  });

  tearDown(() async => db.close());

  group('machines', () {
    test('create + find by asset id', () async {
      final row = await repo.createMachine(
        assetId: 'M-0001',
        name: 'Booth pump',
        family: 'pump',
        model: 'CPX-20',
      );
      expect(row.id, isNotEmpty);
      final MachineRow? found = await repo.findByAssetId('M-0001');
      expect(found, isNotNull);
      expect(found!.name, 'Booth pump');
      expect(await repo.findById(row.id), isNotNull);
    });

    test('duplicate asset ids are refused, never silently renamed',
        () async {
      await repo.createMachine(assetId: 'M-1', name: 'A', family: 'fan');
      await expectLater(
        repo.createMachine(assetId: 'M-1', name: 'B', family: 'fan'),
        throwsA(isA<DuplicateAssetIdException>()),
      );
    });

    test('update refuses a colliding asset id and keeps real changes',
        () async {
      final a = await repo.createMachine(
        assetId: 'M-1',
        name: 'A',
        family: 'fan',
      );
      await repo.createMachine(assetId: 'M-2', name: 'B', family: 'fan');
      await expectLater(
        repo.updateMachine(
          a.id,
          assetId: 'M-2',
          name: 'A2',
          family: 'fan',
        ),
        throwsA(isA<DuplicateAssetIdException>()),
      );
      await repo.updateMachine(
        a.id,
        assetId: 'M-1',
        name: 'A renamed',
        family: 'fan',
        location: 'Line 2',
      );
      final MachineRow? after = await repo.findById(a.id);
      expect(after!.name, 'A renamed');
      expect(after.location, 'Line 2');
    });

    test('archive hides the row until included; unarchive restores it',
        () async {
      final a = await repo.createMachine(
        assetId: 'M-1',
        name: 'Old fan',
        family: 'fan',
      );
      await repo.archiveMachine(a.id);
      final List<MachineRow> hidden =
          await repo.watchMachines().first;
      expect(hidden, isEmpty);
      final List<MachineRow> shown =
          await repo.watchMachines(includeArchived: true).first;
      expect(shown, hasLength(1));
      await repo.unarchiveMachine(a.id);
      expect(await repo.watchMachines().first, hasLength(1));
    });

    test('search matches name, asset id and model', () async {
      await repo.createMachine(
        assetId: 'M-100',
        name: 'North conveyor',
        family: 'conveyor',
        model: 'CV-9',
      );
      await repo.createMachine(
        assetId: 'M-200',
        name: 'South gearbox',
        family: 'gearbox',
      );
      expect(await repo.watchMachines(search: 'north').first, hasLength(1));
      expect(await repo.watchMachines(search: 'M-200').first, hasLength(1));
      expect(await repo.watchMachines(search: 'CV-9').first, hasLength(1));
      expect(await repo.watchMachines(search: 'zzz').first, isEmpty);
    });
  });
}
