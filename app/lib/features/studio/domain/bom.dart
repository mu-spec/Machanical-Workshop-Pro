/// Assembly bill of materials (Phase 09 §18).
///
/// Rows are derived from the persisted components only — identity,
/// type, quantity, applicable dimensions, verified catalogue reference
/// and material reference. Grouping is by (kind + dimension signature
/// + references), so two identical generic gears become one line with
/// qty 2 while a linked-catalogue bearing stays its own line.
///
/// Nothing is invented: empty references stay empty, and a
/// generic-educational component never gains a catalogue code here.
library;

import 'assembly_dto.dart';
import 'studio_types.dart';

class BomRow {
  const BomRow({
    required this.kind,
    required this.description,
    required this.quantity,
    required this.dimensionsText,
    required this.catalogRef,
    required this.materialRef,
    required this.provenance,
    this.componentIds = const <String>[],
  });

  final StudioComponentKind kind;
  final String description;
  final int quantity;
  final String dimensionsText;
  final String? catalogRef;
  final String? materialRef;
  final String provenance;
  final List<String> componentIds;

  List<String> toCsvRow() => <String>[
        kind.label,
        description,
        quantity.toString(),
        dimensionsText,
        catalogRef ?? '',
        materialRef ?? '',
        provenance,
      ];
}

const List<String> kBomHeader = <String>[
  'type',
  'description',
  'quantity',
  'dimensions',
  'catalogue_ref',
  'material_ref',
  'provenance',
];

/// Groups components only when all stored dimension values and references
/// match exactly. Ordered by kind then
/// description for a stable export.
List<BomRow> buildBom(MechanicalAssembly assembly) {
  final Map<String, List<StudioComponent>> groups =
      <String, List<StudioComponent>>{};
  for (final StudioComponent c in assembly.components) {
    final String key = '${c.kind.name}|'
        '${c.dims.toJson()}|'
        '${c.catalogRef ?? ''}|'
        '${c.materialRef ?? ''}|'
        '${c.provenance}';
    groups.putIfAbsent(key, () => <StudioComponent>[]).add(c);
  }

  final List<BomRow> rows = <BomRow>[];
  for (final List<StudioComponent> members in groups.values) {
    final StudioComponent first = members.first;
    rows.add(BomRow(
      kind: first.kind,
      description: first.name,
      quantity: members.length,
      dimensionsText: _bomDims(first),
      catalogRef: first.catalogRef,
      materialRef: first.materialRef,
      provenance: first.provenance,
      componentIds: members
          .map((StudioComponent c) => c.id)
          .toList(growable: false),
    ));
  }
  rows.sort((BomRow a, BomRow b) {
    final int byKind = a.kind.index.compareTo(b.kind.index);
    if (byKind != 0) return byKind;
    return a.description.compareTo(b.description);
  });
  return rows;
}

/// Dimension signature used for grouping (canonical values, mm display
/// rounding — two components that display identically group together).
String _dimsSignature(StudioComponent c) {
  final StudioDims d = c.dims;
  String n(double? v) => v == null ? '' : (v * 1000).toStringAsFixed(3);
  switch (c.kind) {
    case StudioComponentKind.gear:
      return 'z${d.teeth}|m${n(d.moduleM)}|b${n(d.boreM)}';
    case StudioComponentKind.shaft:
      return 'd${n(d.diameterM)}|l${n(d.lengthM)}';
    case StudioComponentKind.bearing:
      return 'b${n(d.boreM)}|o${n(d.outerM)}|w${n(d.widthM)}';
    case StudioComponentKind.pulley:
      return 'p${n(d.pitchDiameterM)}|b${n(d.boreM)}';
    case StudioComponentKind.belt:
      return 'a${d.arrangement ?? ''}';
    case StudioComponentKind.linkage:
      return 'a${n(d.crankM)}|b${n(d.couplerM)}|c${n(d.rockerM)}'
          '|d${n(d.groundM)}';
    case StudioComponentKind.motor:
      return 'r${n(d.rpm)}|dir${d.direction ?? ''}|b${n(d.bodyDiameterM)}';
  }
}

/// Human dimensions text for one representative component.
String _bomDims(StudioComponent c) {
  final StudioDims d = c.dims;
  String mm(double? v) =>
      v == null ? '' : '${(v * 1000).toStringAsFixed(v * 1000 < 10 ? 2 : 1)} mm';
  switch (c.kind) {
    case StudioComponentKind.gear:
      return 'z ${d.teeth}, module ${mm(d.moduleM)}, bore ${mm(d.boreM)}';
    case StudioComponentKind.shaft:
      return '⌀ ${mm(d.diameterM)}, length ${mm(d.lengthM)}';
    case StudioComponentKind.bearing:
      return 'bore ${mm(d.boreM)}, OD ${mm(d.outerM)}, width ${mm(d.widthM)}';
    case StudioComponentKind.pulley:
      return 'pitch ⌀ ${mm(d.pitchDiameterM)}, bore ${mm(d.boreM)}';
    case StudioComponentKind.belt:
      final BeltArrangement? arr = d.arrangement == null
          ? null
          : BeltArrangement.tryParse(d.arrangement!);
      return arr?.label ?? 'Belt';
    case StudioComponentKind.linkage:
      return 'a ${mm(d.crankM)}, b ${mm(d.couplerM)}, c ${mm(d.rockerM)}, '
          'd ${mm(d.groundM)}';
    case StudioComponentKind.motor:
      final DriveDirection? dir = d.direction == null
          ? null
          : DriveDirection.tryParse(d.direction!);
      return '${(d.rpm ?? 0).toStringAsFixed(0)} RPM ${dir?.label ?? ''}, '
          'body ⌀ ${mm(d.bodyDiameterM)}';
  }
}
