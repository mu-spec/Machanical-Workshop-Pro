/// Label helpers for the m72 properties sheet (Phase 09 §14).
library;

import '../domain/assembly_dto.dart';
import '../domain/constraints.dart';
import '../domain/studio_types.dart';
import '../../../features/tools/domain/materials/material_library.dart';

/// Phase 02 material library as dropdown choices (id → label).
Map<String, String> materialChoices() => <String, String>{
      for (final MaterialRecord r in kMaterialLibrary)
        r.id: '${r.designation} — ${r.commonName}',
    };

/// Human description of one attached constraint row.
String constraintRowLabel(MechanicalAssembly assembly, StudioConstraint k) {
  final StudioComponent? a = assembly.componentById(k.fromComponentId);
  final StudioComponent? b = assembly.componentById(k.toComponentId);
  final String an = a?.name ?? '?';
  final String bn = b == null
      ? (k.toComponentId == kStudioGroundId
          ? 'ground'
          : '?')
      : b.name;
  final String ap = a == null ? k.fromPortId : portLabel(a, k.fromPortId);
  final String bp = b == null ? k.toPortId : portLabel(b, k.toPortId);
  return '${k.kind.label}: $an·$ap ↔ $bn·$bp';
}

String portLabel(StudioComponent c, String portId) {
  for (final StudioPort p in portsOf(c)) {
    if (p.id == portId) return p.id;
  }
  return portId;
}
