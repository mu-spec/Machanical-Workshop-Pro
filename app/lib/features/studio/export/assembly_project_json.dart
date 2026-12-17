/// Versioned assembly project export (Phase 09 §18 — "Project file").
///
/// The envelope records what the file is and when it was written; the
/// `assembly` payload is the DTO verbatim (format 1), so a round trip
/// re-opens the exact saved topology, dimensions and drive — never a
/// regenerated approximation.
library;

import 'dart:convert';

import '../domain/assembly_dto.dart';
import '../domain/studio_types.dart';

/// Export envelope type marker.
const String kAssemblyProjectType = 'mwp-assembly-project';

/// Export payload format (independent of the assembly format itself).
const int kAssemblyProjectExportFormat = 1;

/// Serialises [assembly] as a pretty-printed project file.
String encodeAssemblyProject(
  MechanicalAssembly assembly, {
  DateTime? exportedAt,
}) {
  final Map<String, Object?> envelope = <String, Object?>{
    'app': 'mechanical-workshop-pro',
    'type': kAssemblyProjectType,
    'exportFormatVersion': kAssemblyProjectExportFormat,
    'exportedAt':
        (exportedAt ?? DateTime.now()).toUtc().toIso8601String(),
    'assembly': assembly.toJson(),
  };
  return const JsonEncoder.withIndent('  ').convert(envelope);
}

/// Parses a project file, rejecting foreign or malformed documents with
/// [AssemblyFormatException]. Used by the export round-trip tests and
/// available for a future import action.
MechanicalAssembly decodeAssemblyProject(String text) {
  final Object? raw;
  try {
    raw = jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text);
  } on FormatException {
    throw const AssemblyFormatException('not-json');
  }
  if (raw is! Map<String, Object?>) {
    throw const AssemblyFormatException('not-an-assembly-project');
  }
  if (raw['type'] != kAssemblyProjectType) {
    throw const AssemblyFormatException('not-an-assembly-project');
  }
  final Object? version = raw['exportFormatVersion'];
  if (version is! int || version != kAssemblyProjectExportFormat) {
    throw AssemblyFormatException(
        'unsupported-export-format:${version ?? 'missing'}');
  }
  final Object? assembly = raw['assembly'];
  if (assembly is! Map<String, Object?>) {
    throw const AssemblyFormatException('missing-assembly-payload');
  }
  return MechanicalAssembly.fromJson(assembly);
}
