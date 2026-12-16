/// Fabrication design repository — the only thing that touches the
/// `fabrication_designs` table (Phase 04).
///
/// Feature code depends on this interface, never on Drift directly. The
/// stored payload is the Pattern DTO JSON plus the editable form state;
/// restore hands both back so a design reopens exactly as saved.
library;

import 'package:drift/drift.dart';

import '../../core/utils/id.dart';

import '../database/app_database.dart';

/// One saved design, as the feature layer sees it (plain data, no Drift).
class SavedFabricationDesign {
  const SavedFabricationDesign({
    required this.id,
    required this.projectId,
    required this.name,
    required this.familyId,
    required this.engineId,
    required this.engineVersion,
    required this.revision,
    required this.status,
    required this.quantity,
    required this.thicknessM,
    required this.inputsJson,
    required this.patternJson,
    required this.fingerprint,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String name;
  final String familyId;
  final String engineId;
  final int engineVersion;
  final int revision;
  final String status;
  final int quantity;
  final double thicknessM;
  final String inputsJson;
  final String patternJson;
  final String fingerprint;
  final DateTime createdAt;
  final DateTime updatedAt;
}

abstract interface class FabricationRepository {
  /// Newest-first list, optionally scoped to a project.
  Stream<List<SavedFabricationDesign>> watchList({String? projectId});

  Future<SavedFabricationDesign?> byId(String id);

  /// Insert or update (same id = overwrite with a bumped `updatedAt`).
  Future<void> save(SavedFabricationDesign design);

  Future<void> rename(String id, String name);

  /// Attach (or with null, detach) a project link.
  Future<void> setProject(String id, String? projectId);

  Future<void> delete(String id);

  /// Copy a design under a new id ("(copy)" suffix, same revision —
  /// the copy is an independent record from this moment on).
  Future<SavedFabricationDesign?> duplicate(String id);
}

class DriftFabricationRepository implements FabricationRepository {
  DriftFabricationRepository(this._db);

  final AppDatabase _db;

  static SavedFabricationDesign _toDomain(FabricationDesignRow r) =>
      SavedFabricationDesign(
        id: r.id,
        projectId: r.projectId,
        name: r.name,
        familyId: r.familyId,
        engineId: r.engineId,
        engineVersion: r.engineVersion,
        revision: r.revision,
        status: r.status,
        quantity: r.quantity,
        thicknessM: r.thicknessM,
        inputsJson: r.inputsJson,
        patternJson: r.patternJson,
        fingerprint: r.fingerprint,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );

  @override
  Stream<List<SavedFabricationDesign>> watchList({String? projectId}) {
    final SimpleSelectStatement<$FabricationDesignsTable,
            FabricationDesignRow> q = _db.select(_db.fabricationDesigns);
    if (projectId != null) {
      q.where(($FabricationDesignsTable t) => t.projectId.equals(projectId));
    }
    q.orderBy([
      ($FabricationDesignsTable t) =>
          OrderingTerm.desc(t.updatedAt),
    ]);
    return q.watch().map(
          (List<FabricationDesignRow> rows) =>
              rows.map(_toDomain).toList(),
        );
  }

  @override
  Future<SavedFabricationDesign?> byId(String id) async {
    final List<FabricationDesignRow> rows = await (_db
            .select(_db.fabricationDesigns)
          ..where(($FabricationDesignsTable t) => t.id.equals(id)))
        .get();
    return rows.isEmpty ? null : _toDomain(rows.first);
  }

  @override
  Future<void> save(SavedFabricationDesign d) async {
    final DateTime now = DateTime.now();
    await _db.into(_db.fabricationDesigns).insert(
          FabricationDesignsCompanion.insert(
            id: d.id,
            projectId: Value<String?>(d.projectId),
            name: d.name,
            familyId: d.familyId,
            engineId: d.engineId,
            engineVersion: d.engineVersion,
            revision: d.revision,
            status: d.status,
            quantity: d.quantity,
            thicknessM: d.thicknessM,
            inputsJson: d.inputsJson,
            patternJson: d.patternJson,
            fingerprint: d.fingerprint,
            createdAt: d.createdAt,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  @override
  Future<void> rename(String id, String name) async {
    await (_db.update(_db.fabricationDesigns)
          ..where(($FabricationDesignsTable t) => t.id.equals(id)))
        .write(FabricationDesignsCompanion(
      name: Value<String>(name.trim()),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }

  @override
  Future<void> setProject(String id, String? projectId) async {
    await (_db.update(_db.fabricationDesigns)
          ..where(($FabricationDesignsTable t) => t.id.equals(id)))
        .write(FabricationDesignsCompanion(
      projectId: Value<String?>(projectId),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }

  @override
  @override
  Future<SavedFabricationDesign?> duplicate(String id) async {
    final SavedFabricationDesign? d = await byId(id);
    if (d == null) return null;
    final DateTime now = DateTime.now();
    String name = '${d.name} (copy)';
    if (name.length > 80) name = name.substring(0, 80);
    final SavedFabricationDesign copy = SavedFabricationDesign(
      id: newUuidV4(),
      projectId: d.projectId,
      name: name,
      familyId: d.familyId,
      engineId: d.engineId,
      engineVersion: d.engineVersion,
      revision: d.revision,
      status: d.status,
      quantity: d.quantity,
      thicknessM: d.thicknessM,
      inputsJson: d.inputsJson,
      patternJson: d.patternJson,
      fingerprint: d.fingerprint,
      createdAt: now,
      updatedAt: now,
    );
    await save(copy);
    return copy;
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.fabricationDesigns)
          ..where(($FabricationDesignsTable t) => t.id.equals(id)))
        .go();
  }
}
