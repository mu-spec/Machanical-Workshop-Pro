/// Backup format v3: the four Phase 03 sections — calculation history,
/// presets, custom formulas, material links — their manifest counts, the
/// record validation behind every refusal, and the version boundary that
/// keeps v1/v2 files from carrying data they must leave alone.
///
/// Pure Dart — no database, no file I/O. v3 files are what this build
/// writes, so the fixtures come straight from [BackupFormat.build]; the
/// v1/v2 fixtures downgrade that output and re-sign with the same public
/// canonical-JSON + SHA-256 path the writer uses.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

Map<String, Object?> _signed(Map<String, Object?> unsigned) {
  final String canonical = BackupFormat.canonicalJson(unsigned);
  final String sum = sha256.convert(utf8.encode(canonical)).toString();
  return <String, Object?>{...unsigned, 'checksum': sum};
}

BackupProject _project() => BackupProject(
      id: 'p-1',
      name: 'Pump rebuild',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
      deletedAt: null,
    );

BackupSettings _settings() => BackupSettings(
      unitSystem: 'metric',
      onboardingCompleted: true,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

BackupCalculation _calculation({String id = 'calc-1', String? projectId}) {
  return BackupCalculation(
    id: id,
    calculatorId: 'c01',
    title: 'Gear ratio 20/40 @ 1500 RPM',
    formulaVersion: 'c01-v1',
    inputsJson: '{"driverTeeth":20,"drivenTeeth":40,"inputSpeed":1500}',
    selectsJson: '{"inputSpeedUnit":"rpm","outputSpeedUnit":"rpm"}',
    outputsJson: '{"outputSpeed":750,"torqueMultiplier":2}',
    projectId: projectId,
    createdAt: DateTime.utc(2026, 12, 12, 9, 30),
  );
}

BackupPreset _preset({String id = 'preset-1'}) {
  return BackupPreset(
    id: id,
    calculatorId: 'c01',
    name: '20/40 @ 1500 rpm',
    inputsJson: '{"driverTeeth":20,"drivenTeeth":40}',
    selectsJson: '{"inputSpeedUnit":"rpm"}',
    createdAt: DateTime.utc(2026, 12, 12, 9, 31),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 31),
  );
}

BackupCustomFormula _formula({String id = 'formula-1'}) {
  return BackupCustomFormula(
    id: id,
    name: 'Beam deflection',
    expression: 'F * L ** 3 / (48 * E * I)',
    variablesJson: '[{"name":"F"},{"name":"L"},{"name":"E"},{"name":"I"}]',
    outputLabel: 'deflection',
    outputUnit: 'm',
    createdAt: DateTime.utc(2026, 12, 12, 9, 32),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 32),
  );
}

BackupMaterialLink _link({
  String materialId = 'astm-a36',
  String kind = 'part',
  String refId = 'sp-1',
}) {
  return BackupMaterialLink(
    materialId: materialId,
    kind: kind,
    refId: refId,
    note: 'frame plate',
    createdAt: DateTime.utc(2026, 12, 12, 9, 33),
  );
}

Map<String, Object?> _v3Doc({
  List<BackupCalculation> calculations = const <BackupCalculation>[],
  List<BackupPreset> presets = const <BackupPreset>[],
  List<BackupCustomFormula> formulas = const <BackupCustomFormula>[],
  List<BackupMaterialLink> links = const <BackupMaterialLink>[],
  List<BackupSavedPart> savedParts = const <BackupSavedPart>[],
  List<BackupProjectPart> projectParts = const <BackupProjectPart>[],
}) {
  return BackupFormat.build(
    projects: <BackupProject>[_project()],
    settings: _settings(),
    createdAt: DateTime.utc(2026, 12, 12),
    savedParts: savedParts,
    projectParts: projectParts,
    calculationHistory: calculations,
    calcPresets: presets,
    customFormulas: formulas,
    materialLinks: links,
  );
}

/// The current writer's v3 document downgraded to [formatVersion], keeping
/// only the Phase 03 sections/counts the test asks for, re-signed — the
/// same hand-assembly a mis-versioned file would have.
Map<String, Object?> _downgrade(
  Map<String, Object?> v3, {
  required int formatVersion,
  bool keepPhase03Sections = false,
  bool keepPhase03Counts = false,
}) {
  final Map<String, Object?> contents =
      Map<String, Object?>.from(v3['contents'] as Map<String, Object?>);
  final Map<String, Object?> manifest =
      Map<String, Object?>.from(v3['manifest'] as Map<String, Object?>);
  if (!keepPhase03Sections) {
    contents
      ..remove('calculationHistory')
      ..remove('calcPresets')
      ..remove('customFormulas')
      ..remove('materialLinks');
  }
  if (!keepPhase03Counts) {
    manifest
      ..remove('calculationCount')
      ..remove('presetCount')
      ..remove('formulaCount')
      ..remove('materialLinkCount');
  }
  // The helper targets v1/v2 (and any pre-v4) — a genuine older file never
  // carried the Phase 04 section, so it goes with the rest of the future.
  contents.remove('fabricationDesigns');
  manifest.remove('fabricationDesignCount');
  // …and every phase after that (05, 06, 07): sections and counts.
  contents
    ..remove('cutJobs')
    ..remove('cutPlans')
    ..remove('stockItems')
    ..remove('stockMovements')
    ..remove('customers')
    ..remove('quotations')
    ..remove('quoteLines')
    ..remove('invoices')
    ..remove('projectServiceLinks')
    ..remove('machines')
    ..remove('investigations')
    ..remove('inspections')
    ..remove('serviceRecords')
    ..remove('maintenanceSchedules')
        ..remove('modelDocuments')
        ..remove('drawingDocuments')
        ..remove('drawingAnnotations')
        ..remove('nestingJobs')
        ..remove('nestingPlans')
        ..remove('mechanicalAssemblies');
  manifest
    ..remove('cutJobCount')
    ..remove('cutPlanCount')
    ..remove('stockItemCount')
    ..remove('stockMovementCount')
    ..remove('customerCount')
    ..remove('quotationCount')
    ..remove('quoteLineCount')
    ..remove('invoiceCount')
    ..remove('serviceLinkCount')
    ..remove('machineCount')
    ..remove('investigationCount')
    ..remove('inspectionCount')
    ..remove('serviceRecordCount')
    ..remove('scheduleCount')
        ..remove('modelDocumentCount')
        ..remove('drawingDocumentCount')
        ..remove('drawingAnnotationCount')
        ..remove('nestingJobCount')
        ..remove('nestingPlanCount')
        ..remove('mechanicalAssemblyCount');
  if (formatVersion == 1) {
    // A genuine v1 file never had Phase 02 either.
    contents
      ..remove('savedParts')
      ..remove('projectParts');
    manifest
      ..remove('savedPartCount')
      ..remove('associationCount');
  }
  final Map<String, Object?> unsigned = Map<String, Object?>.from(v3)
    ..remove('checksum')
    ..['formatVersion'] = formatVersion
    ..['schemaVersion'] = formatVersion == 1
        ? kBackupLegacyV1SchemaVersion
        : kBackupLegacyV2SchemaVersion
    ..['contents'] = contents
    ..['manifest'] = manifest;
  return _signed(unsigned);
}

Uint8List _bytes(Map<String, Object?> doc) =>
    Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(doc)));

void expectRejection(Map<String, Object?> doc, BackupRejection reason) {
  expect(
    () => BackupFormat.parse(_bytes(doc)),
    throwsA(isA<BackupFormatException>()
        .having((BackupFormatException e) => e.reason, 'reason', reason)),
    reason: 'expected rejection ${reason.name}',
  );
}

void main() {
  group('v3 writing and round trip', () {
    test('build writes the current format with all sections', () {
      final Map<String, Object?> doc = _v3Doc(
        calculations: <BackupCalculation>[_calculation()],
        presets: <BackupPreset>[_preset()],
        formulas: <BackupCustomFormula>[_formula()],
        links: <BackupMaterialLink>[_link()],
      );
      expect(doc['formatVersion'], kBackupFormatVersion);
      expect(doc['schemaVersion'], kBackupSchemaVersion);
      final Map<String, Object?> contents =
          doc['contents'] as Map<String, Object?>;
      expect(contents['savedParts'], isEmpty);
      expect(contents['projectParts'], isEmpty);
      expect(contents['calculationHistory'], hasLength(1));
      expect(contents['calcPresets'], hasLength(1));
      expect(contents['customFormulas'], hasLength(1));
      expect(contents['materialLinks'], hasLength(1));
      expect(contents['fabricationDesigns'], isEmpty);
      final Map<String, Object?> manifest =
          doc['manifest'] as Map<String, Object?>;
      expect(manifest['savedPartCount'], 0);
      expect(manifest['associationCount'], 0);
      expect(manifest['calculationCount'], 1);
      expect(manifest['presetCount'], 1);
      expect(manifest['formulaCount'], 1);
      expect(manifest['materialLinkCount'], 1);
      expect(manifest['fabricationDesignCount'], 0);
    });

    test('every Phase 03 field survives build → encode → parse', () {
      final Map<String, Object?> doc = _v3Doc(
        calculations: <BackupCalculation>[
          _calculation(projectId: 'p-1'),
          _calculation(id: 'calc-2'),
        ],
        presets: <BackupPreset>[_preset()],
        formulas: <BackupCustomFormula>[_formula()],
        links: <BackupMaterialLink>[_link()],
      );
      final ParsedBackup parsed = BackupFormat.parse(_bytes(doc));

      expect(parsed.calculationHistory, hasLength(2));
      final BackupCalculation first = parsed.calculationHistory!
          .firstWhere((BackupCalculation c) => c.id == 'calc-1');
      expect(first.calculatorId, 'c01');
      expect(first.title, 'Gear ratio 20/40 @ 1500 RPM');
      expect(first.formulaVersion, 'c01-v1');
      expect(first.inputsJson, '{"driverTeeth":20,"drivenTeeth":40,"inputSpeed":1500}');
      expect(first.selectsJson, '{"inputSpeedUnit":"rpm","outputSpeedUnit":"rpm"}');
      expect(first.outputsJson, '{"outputSpeed":750,"torqueMultiplier":2}');
      expect(first.projectId, 'p-1');
      expect(first.createdAt, DateTime.utc(2026, 12, 12, 9, 30));
      final BackupCalculation second = parsed.calculationHistory!
          .firstWhere((BackupCalculation c) => c.id == 'calc-2');
      expect(second.projectId, isNull);

      expect(parsed.calcPresets, hasLength(1));
      final BackupPreset preset = parsed.calcPresets!.single;
      expect(preset.calculatorId, 'c01');
      expect(preset.name, '20/40 @ 1500 rpm');
      expect(preset.inputsJson, '{"driverTeeth":20,"drivenTeeth":40}');
      expect(preset.updatedAt, DateTime.utc(2026, 12, 12, 9, 31));

      expect(parsed.customFormulas, hasLength(1));
      final BackupCustomFormula formula = parsed.customFormulas!.single;
      expect(formula.name, 'Beam deflection');
      expect(formula.expression, 'F * L ** 3 / (48 * E * I)');
      expect(formula.variablesJson,
          '[{"name":"F"},{"name":"L"},{"name":"E"},{"name":"I"}]');
      expect(formula.outputLabel, 'deflection');
      expect(formula.outputUnit, 'm');

      expect(parsed.materialLinks, hasLength(1));
      final BackupMaterialLink link = parsed.materialLinks!.single;
      expect(link.materialId, 'astm-a36');
      expect(link.kind, 'part');
      expect(link.refId, 'sp-1');
      expect(link.note, 'frame plate');
      expect(link.createdAt, DateTime.utc(2026, 12, 12, 9, 33));

      expect(parsed.calculationCount, 2);
      expect(parsed.calcPresets, isNotNull);
      expect(parsed.customFormulas, isNotNull);
      expect(parsed.materialLinks, isNotNull);
    });

    test('empty Phase 03 sections are honest empties, not nulls', () {
      final ParsedBackup parsed = BackupFormat.parse(_bytes(_v3Doc()));
      expect(parsed.calculationHistory, isNotNull);
      expect(parsed.calculationHistory, isEmpty);
      expect(parsed.calcPresets, isNotNull);
      expect(parsed.calcPresets, isEmpty);
      expect(parsed.customFormulas, isNotNull);
      expect(parsed.customFormulas, isEmpty);
      expect(parsed.materialLinks, isNotNull);
      expect(parsed.materialLinks, isEmpty);
      expect(parsed.calculationCount, 0);
    });

    test('a calculation exported to a project outside the file refuses', () {
      final Map<String, Object?> doc = _v3Doc(
        calculations: <BackupCalculation>[
          _calculation(projectId: 'p-missing'),
        ],
      );
      expectRejection(doc, BackupRejection.invalidCalculation);
    });
  });

  group('v3 section validation', () {
    test('duplicate calculation ids refuse', () {
      expectRejection(
        _v3Doc(calculations: <BackupCalculation>[
          _calculation(),
          _calculation(),
        ]),
        BackupRejection.duplicateCalculationId,
      );
    });

    test('duplicate preset ids refuse', () {
      expectRejection(
        _v3Doc(presets: <BackupPreset>[_preset(), _preset()]),
        BackupRejection.duplicatePresetId,
      );
    });

    test('duplicate formula ids refuse', () {
      expectRejection(
        _v3Doc(formulas: <BackupCustomFormula>[_formula(), _formula()]),
        BackupRejection.duplicateFormulaId,
      );
    });

    test('duplicate material links refuse', () {
      expectRejection(
        _v3Doc(links: <BackupMaterialLink>[_link(), _link()]),
        BackupRejection.duplicateMaterialLink,
      );
    });

    test('a calculation whose inputsJson is not an object refuses', () {
      final Map<String, Object?> doc = _v3Doc(
        calculations: <BackupCalculation>[
          BackupCalculation(
            id: 'calc-1',
            calculatorId: 'c01',
            title: 'Bad inputs',
            formulaVersion: 'c01-v1',
            inputsJson: '[]',
            selectsJson: '{}',
            outputsJson: '{}',
            createdAt: DateTime.utc(2026, 12, 12),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidCalculation);
    });

    test('a preset with a blank name refuses', () {
      final Map<String, Object?> doc = _v3Doc(
        presets: <BackupPreset>[
          BackupPreset(
            id: 'preset-1',
            calculatorId: 'c01',
            name: '   ',
            inputsJson: '{}',
            selectsJson: '{}',
            createdAt: DateTime.utc(2026, 12, 12),
            updatedAt: DateTime.utc(2026, 12, 12),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidPreset);
    });

    test('a formula whose variablesJson is not an array refuses', () {
      final Map<String, Object?> doc = _v3Doc(
        formulas: <BackupCustomFormula>[
          BackupCustomFormula(
            id: 'formula-1',
            name: 'Bad vars',
            expression: 'a + b',
            variablesJson: '{"name":"a"}',
            outputLabel: 'x',
            outputUnit: 'm',
            createdAt: DateTime.utc(2026, 12, 12),
            updatedAt: DateTime.utc(2026, 12, 12),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidFormula);
    });

    test('a material link with an unknown kind refuses', () {
      final Map<String, Object?> doc = _v3Doc(
        links: <BackupMaterialLink>[
          BackupMaterialLink(
            materialId: 'astm-a36',
            kind: 'stock', // not part/project
            refId: 'st-1',
            createdAt: DateTime.utc(2026, 12, 12),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidMaterialLink);
    });

    test('a v3 document missing a Phase 03 section refuses', () {
      final Map<String, Object?> doc = _v3Doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents'] as Map<String, Object?>)
            ..remove('customFormulas');
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['contents'] = contents;
      expectRejection(_signed(tampered), BackupRejection.invalidStructure);
    });

    test('a v3 document missing a Phase 03 manifest count refuses', () {
      final Map<String, Object?> doc = _v3Doc();
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..remove('formulaCount');
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['manifest'] = manifest;
      expectRejection(_signed(tampered), BackupRejection.invalidStructure);
    });

    test('a Phase 03 count that disagrees with its section refuses', () {
      final Map<String, Object?> doc =
          _v3Doc(calculations: <BackupCalculation>[_calculation()]);
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..['calculationCount'] = 5;
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['manifest'] = manifest;
      expectRejection(_signed(tampered), BackupRejection.countMismatch);
    });

    test('a v3 document still requires the Phase 02 sections', () {
      final Map<String, Object?> doc = _v3Doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents'] as Map<String, Object?>)
            ..remove('savedParts');
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['contents'] = contents;
      expectRejection(_signed(tampered), BackupRejection.invalidStructure);
    });
  });

  group('v1/v2 files refuse Phase 03 data', () {
    test('a v2 document carrying Phase 03 sections refuses', () {
      final Map<String, Object?> doc = _downgrade(
        _v3Doc(calculations: <BackupCalculation>[_calculation()]),
        formatVersion: 2,
        keepPhase03Sections: true,
        // Counts stripped: the contents check is the one under test.
      );
      expectRejection(doc, BackupRejection.invalidStructure);
    });

    test('a v2 manifest claiming Phase 03 counts refuses', () {
      final Map<String, Object?> doc = _downgrade(
        _v3Doc(calculations: <BackupCalculation>[_calculation()]),
        formatVersion: 2,
        keepPhase03Counts: true,
        // Sections stripped: the manifest check is the one under test.
      );
      expectRejection(doc, BackupRejection.countMismatch);
    });

    test('a v1 document carrying Phase 03 sections refuses', () {
      final Map<String, Object?> doc = _downgrade(
        _v3Doc(calculations: <BackupCalculation>[_calculation()]),
        formatVersion: 1,
        keepPhase03Sections: true,
      );
      expectRejection(doc, BackupRejection.invalidStructure);
    });

    test('a v1 manifest claiming Phase 03 counts refuses', () {
      final Map<String, Object?> doc = _downgrade(
        _v3Doc(calculations: <BackupCalculation>[_calculation()]),
        formatVersion: 1,
        keepPhase03Counts: true,
      );
      expectRejection(doc, BackupRejection.countMismatch);
    });

    test('a downgraded v2 file parses with Phase 03 sections null', () {
      final ParsedBackup parsed = BackupFormat.parse(
        _bytes(_downgrade(_v3Doc(), formatVersion: 2)),
      );
      expect(parsed.savedParts, isNotNull);
      expect(parsed.calculationHistory, isNull,
          reason: 'null means restore leaves current history alone');
      expect(parsed.calcPresets, isNull);
      expect(parsed.customFormulas, isNull);
      expect(parsed.materialLinks, isNull);
      expect(parsed.calculationCount, 0);
    });
  });
}
