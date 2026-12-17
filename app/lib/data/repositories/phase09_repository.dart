/// Phase 09 persistence: saved mechanical assemblies (m71 reopen,
/// rename, duplicate, delete, project association).
///
/// The document JSON is written verbatim — reopen parses the stored
/// DTO and NEVER regenerates components, so historical dimensions and
/// topology survive edits elsewhere in the app.
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/utils/id.dart';
import '../../features/studio/domain/assembly_dto.dart';
import '../../features/studio/domain/studio_types.dart';
import '../database/app_database.dart';
import '../database/tables.dart';

class MechanicalAssemblyRepository {
  MechanicalAssemblyRepository(this._db);

  final AppDatabase _db;

  Stream<List<MechanicalAssemblyRow>> watchAll() {
    return (_db.select(_db.mechanicalAssemblies)
          ..orderBy([
            (MechanicalAssemblies t) => OrderingTerm(
                expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<List<MechanicalAssemblyRow>> watchForProject(String projectId) {
    return (_db.select(_db.mechanicalAssemblies)
          ..where((MechanicalAssemblies t) => t.projectId.equals(projectId))
          ..orderBy([
            (MechanicalAssemblies t) => OrderingTerm(
                expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<MechanicalAssemblyRow?> byId(String id) => (_db
          .select(_db.mechanicalAssemblies)
        ..where((MechanicalAssemblies t) => t.id.equals(id)))
      .getSingleOrNull();

  /// Creates a row from [doc] and returns the assigned id. The stored
  /// document is [doc]'s JSON exactly (revision stamped into it).
  Future<String> create(MechanicalAssembly doc) async {
    final String id = newUuidV4();
    final DateTime now = DateTime.now();
    final MechanicalAssembly stamped =
        doc.copyWith(revision: 1);
    await _db.into(_db.mechanicalAssemblies).insert(
          MechanicalAssembliesCompanion.insert(
            id: id,
            projectId: Value<String?>(doc.projectId),
            name: stamped.name,
            revision: Value<int>(stamped.revision),
            documentJson: _encode(stamped, id: id),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  /// Saves the document under [id] (create-on-miss), bumping the
  /// revision and updatedAt so row and document always agree. Returns
  /// the id that now exists plus the revision written.
  Future<({String id, int revision})> save(
      String? id, MechanicalAssembly doc) async {
    final DateTime now = DateTime.now();
    if (id == null) {
      final String newId = await create(doc);
      return (id: newId, revision: 1);
    }
    final MechanicalAssemblyRow? existing = await byId(id);
    if (existing == null) {
      // Known id, missing row: re-create it under that id rather than
      // minting a second document.
      final int revision = 1;
      final MechanicalAssembly stamped = doc.copyWith(revision: revision);
      await _db.into(_db.mechanicalAssemblies).insert(
        MechanicalAssembliesCompanion.insert(
          id: id,
          name: stamped.name,
          projectId: Value<String?>(stamped.projectId),
          revision: Value<int>(revision),
          documentJson: _encode(stamped, id: id),
          createdAt: now,
          updatedAt: now,
        ),
      );
      return (id: id, revision: revision);
    }
    final int revision = existing.revision + 1;
    final MechanicalAssembly stamped = doc.copyWith(revision: revision);
    await (_db.update(_db.mechanicalAssemblies)
          ..where((MechanicalAssemblies t) => t.id.equals(id)))
        .write(MechanicalAssembliesCompanion(
      name: Value<String>(stamped.name),
      projectId: Value<String?>(stamped.projectId),
      revision: Value<int>(revision),
      documentJson: Value<String>(_encode(stamped, id: id)),
      updatedAt: Value<DateTime>(now),
    ));
    return (id: id, revision: revision);
  }

  Future<void> rename(String id, String name) async {
    final row = await byId(id);
    if (row == null) throw StateError('assembly $id not found');
    await save(id, _decode(row.documentJson).copyWith(name: name));
  }

  Future<void> setProject(String id, String? projectId) async {
    final row = await byId(id);
    if (row == null) throw StateError('assembly $id not found');
    final doc = _decode(row.documentJson);
    await save(id, projectId == null
        ? doc.copyWith(clearProject: true)
        : doc.copyWith(projectId: projectId));
  }

  /// Duplicates the row as a fresh document (revision 1, " (copy)").
  Future<String> duplicate(String id) async {
    final MechanicalAssemblyRow? row = await byId(id);
    if (row == null) {
      throw StateError('assembly $id not found');
    }
    final MechanicalAssembly doc = _decode(row.documentJson);
    final MechanicalAssembly copy = MechanicalAssembly(
      id: 'draft',
      name: '${row.name} (copy)',
      revision: 1,
      projectId: row.projectId,
      components: doc.components,
      constraints: doc.constraints,
      enteredUnits: doc.enteredUnits,
      engineVersion: doc.engineVersion,
    );
    return create(copy);
  }

  Future<void> delete(String id) => (_db.delete(_db.mechanicalAssemblies)
        ..where((MechanicalAssemblies t) => t.id.equals(id)))
      .go();

  /// Parses the stored document. Throws [AssemblyFormatException] when
  /// the row is corrupt — surfaced as an honest error, never a
  /// silently rebuilt assembly.
  MechanicalAssembly load(String id, MechanicalAssemblyRow row) =>
      _decode(row.documentJson);

  static String _encode(MechanicalAssembly doc, {required String id}) {
    // The DTO id stays the document's own id; the row id is the same
    // value written by create/save (both pass the row id here).
    final Map<String, Object?> json = doc.toJson();
    json['id'] = id;
    // Reject malformed/dangling documents before they reach durable storage.
    MechanicalAssembly.fromJson(json);
    return jsonEncode(json);
  }

  static MechanicalAssembly _decode(String json) {
    try {
      return MechanicalAssembly.fromJson(jsonDecodeDart(json));
    } on AssemblyFormatException {
      rethrow;
    } on Object {
      throw const AssemblyFormatException('invalid-assembly-document');
    }
  }
}

Map<String, Object?> jsonDecodeDart(String text) {
  final Object? v = jsonDecode(text);
  if (v is! Map<String, Object?>) {
    throw const AssemblyFormatException('not-json-object');
  }
  return v;
}
