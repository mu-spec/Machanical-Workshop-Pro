/// Canvas geometry for the approved component families: bounding radii
/// for hit-testing/fit, default (generic, educational) dimensions for
/// the palette, and the dimension labels the properties inspector and
/// selected-component overlay show.
///
/// Every number here is a user-editable generic starting point. Nothing
/// is a catalogue claim — components linked to a verified Phase 02
/// record carry `provenance: catalogue-verified` on the component
/// itself, set only by the user's explicit link.
library;

import 'dart:math' as math;

import 'assembly_dto.dart';
import 'studio_types.dart';

/// Default dimensions per kind — round generic values, clearly editable.
StudioDims defaultDimsFor(StudioComponentKind kind) {
  switch (kind) {
    case StudioComponentKind.gear:
      return const StudioDims(teeth: 20, moduleM: 0.0015, boreM: 0.006);
    case StudioComponentKind.shaft:
      return const StudioDims(diameterM: 0.012, lengthM: 0.08);
    case StudioComponentKind.bearing:
      return const StudioDims(boreM: 0.012, outerM: 0.032, widthM: 0.011);
    case StudioComponentKind.pulley:
      return const StudioDims(pitchDiameterM: 0.08, boreM: 0.008);
    case StudioComponentKind.belt:
      return const StudioDims(arrangement: 'open');
    case StudioComponentKind.linkage:
      return const StudioDims(
        crankM: 0.04,
        couplerM: 0.08,
        rockerM: 0.06,
        groundM: 0.09,
        branch: 1,
        crankAngle0: 0.0,
      );
    case StudioComponentKind.motor:
      return const StudioDims(
        bodyDiameterM: 0.07,
        rpm: 60.0,
        direction: 'counterclockwise',
      );
  }
}

/// Gear pitch radius (metres): r = m·z/2.
double pitchRadiusM(StudioComponent c) {
  if (c.kind != StudioComponentKind.gear) return 0;
  final double? m = c.dims.moduleM;
  final int? z = c.dims.teeth;
  if (m == null || z == null) return 0;
  return m * z / 2.0;
}

/// Outside radius of the drawn toothed circle (pitch + one module).
double gearOuterRadiusM(StudioComponent c) {
  final double? m = c.dims.moduleM;
  return pitchRadiusM(c) + (m ?? 0);
}

/// Pulley pitch radius (metres).
double pulleyRadiusM(StudioComponent c) {
  if (c.kind != StudioComponentKind.pulley) return 0;
  return (c.dims.pitchDiameterM ?? 0) / 2.0;
}

/// Effective drawing radius used for hit-testing, selection bounds and
/// fit-to-view. Belts have no radius of their own — their bounds are
/// covered by the pulleys they connect (the fit helper includes those).
double boundingRadiusM(StudioComponent c) {
  switch (c.kind) {
    case StudioComponentKind.gear:
      return math.max(gearOuterRadiusM(c), 0.004);
    case StudioComponentKind.shaft:
      return math.max((c.dims.diameterM ?? 0.01) / 2.0, 0.004);
    case StudioComponentKind.bearing:
      return math.max((c.dims.outerM ?? 0.03) / 2.0, 0.004);
    case StudioComponentKind.pulley:
      return math.max(pulleyRadiusM(c), 0.004);
    case StudioComponentKind.motor:
      return math.max((c.dims.bodyDiameterM ?? 0.07) / 2.0, 0.01);
    case StudioComponentKind.belt:
      return 0;
    case StudioComponentKind.linkage:
      // Conservative reachable extent about pivot A.
      final double a = c.dims.crankM ?? 0.04;
      final double b = c.dims.couplerM ?? 0.08;
      final double cc = c.dims.rockerM ?? 0.06;
      final double d = c.dims.groundM ?? 0.09;
      return math.max(a, d) + math.max(b, cc);
  }
}

/// Component label used on the canvas when selected (and in lists).
String componentLabel(StudioComponent c) => c.name;

/// The selected-component dimension string shown in the overlay and the
/// properties header. Metres are converted to millimetres for display —
/// canonical storage never changes.
String dimensionLabel(StudioComponent c) {
  final StudioDims d = c.dims;
  String mm(double? v, String unit) =>
      v == null ? '' : '${(v * 1000).toStringAsFixed(v * 1000 < 10 ? 2 : 1)} $unit';
  switch (c.kind) {
    case StudioComponentKind.gear:
      final String bore = d.boreM == null ? '' : ' · bore ${mm(d.boreM, 'mm')}';
      return 'z ${d.teeth} · module ${mm(d.moduleM, 'mm')}'
          ' · pitch ⌀${mm((d.moduleM ?? 0) * (d.teeth ?? 0), 'mm')}$bore';
    case StudioComponentKind.shaft:
      return '⌀${mm(d.diameterM, 'mm')} · length ${mm(d.lengthM, 'mm')}';
    case StudioComponentKind.bearing:
      return 'bore ${mm(d.boreM, 'mm')} · OD ${mm(d.outerM, 'mm')}'
          ' · width ${mm(d.widthM, 'mm')}';
    case StudioComponentKind.pulley:
      final String bore = d.boreM == null ? '' : ' · bore ${mm(d.boreM, 'mm')}';
      return 'pitch ⌀${mm(d.pitchDiameterM, 'mm')}$bore';
    case StudioComponentKind.belt:
      final BeltArrangement? arr = d.arrangement == null
          ? null
          : BeltArrangement.tryParse(d.arrangement!);
      return arr?.label ?? 'Belt';
    case StudioComponentKind.linkage:
      return 'a ${mm(d.crankM, 'mm')} · b ${mm(d.couplerM, 'mm')}'
          ' · c ${mm(d.rockerM, 'mm')} · d ${mm(d.groundM, 'mm')}';
    case StudioComponentKind.motor:
      final DriveDirection? dir = d.direction == null
          ? null
          : DriveDirection.tryParse(d.direction!);
      return '${d.rpm?.toStringAsFixed(0) ?? '0'} RPM ${dir?.label ?? ''}'
          ' · body ⌀${mm(d.bodyDiameterM, 'mm')}';
  }
}

/// Short type label for BOM and palette rows.
String kindLabel(StudioComponentKind kind) => kind.label;

/// The editable dimensions of a component in a stable, meaningful
/// order for the properties sheet.
List<StudioDimension> dimensionsFor(StudioComponent c) {
  switch (c.kind) {
    case StudioComponentKind.gear:
      return const <StudioDimension>[
        StudioDimension.teeth,
        StudioDimension.module,
        StudioDimension.bore,
      ];
    case StudioComponentKind.shaft:
      return const <StudioDimension>[
        StudioDimension.diameter,
        StudioDimension.length,
      ];
    case StudioComponentKind.bearing:
      return const <StudioDimension>[
        StudioDimension.bore,
        StudioDimension.outer,
        StudioDimension.width,
      ];
    case StudioComponentKind.pulley:
      return const <StudioDimension>[
        StudioDimension.pitchDiameter,
        StudioDimension.bore,
      ];
    case StudioComponentKind.belt:
      return const <StudioDimension>[
        StudioDimension.arrangement,
      ];
    case StudioComponentKind.motor:
      return const <StudioDimension>[
        StudioDimension.rpm,
        StudioDimension.bodyDiameter,
      ];
    case StudioComponentKind.linkage:
      return const <StudioDimension>[
        StudioDimension.crank,
        StudioDimension.coupler,
        StudioDimension.rocker,
        StudioDimension.ground,
      ];
  }
}

/// Current value of an editable dimension (null = not set).
double? readDim(StudioComponent c, StudioDimension d) {
  switch (d) {
    case StudioDimension.teeth:
      return c.dims.teeth?.toDouble();
    case StudioDimension.module:
      return c.dims.moduleM;
    case StudioDimension.pitchDiameter:
      return c.dims.pitchDiameterM;
    case StudioDimension.diameter:
      return c.dims.diameterM;
    case StudioDimension.bore:
      return c.dims.boreM;
    case StudioDimension.outer:
      return c.dims.outerM;
    case StudioDimension.width:
      return c.dims.widthM;
    case StudioDimension.length:
      return c.dims.lengthM;
    case StudioDimension.bodyDiameter:
      return c.dims.bodyDiameterM;
    case StudioDimension.crank:
      return c.dims.crankM;
    case StudioDimension.coupler:
      return c.dims.couplerM;
    case StudioDimension.rocker:
      return c.dims.rockerM;
    case StudioDimension.ground:
      return c.dims.groundM;
    case StudioDimension.rpm:
      return c.dims.rpm;
    case StudioDimension.arrangement:
      return null;
  }
}

/// Sheet label for a dimension.
String dimensionLabelFor(StudioDimension d) {
  switch (d) {
    case StudioDimension.teeth:
      return 'Teeth (z)';
    case StudioDimension.module:
      return 'Module';
    case StudioDimension.pitchDiameter:
      return 'Pitch diameter';
    case StudioDimension.diameter:
      return 'Shaft diameter';
    case StudioDimension.bore:
      return 'Bore';
    case StudioDimension.outer:
      return 'Outside diameter';
    case StudioDimension.width:
      return 'Width';
    case StudioDimension.length:
      return 'Length';
    case StudioDimension.bodyDiameter:
      return 'Body diameter';
    case StudioDimension.crank:
      return 'Crank length';
    case StudioDimension.coupler:
      return 'Coupler length';
    case StudioDimension.rocker:
      return 'Rocker length';
    case StudioDimension.ground:
      return 'Ground link';
    case StudioDimension.rpm:
      return 'Input speed';
    case StudioDimension.arrangement:
      return 'Belt arrangement';
  }
}

/// Honest helper text under each field.
String dimensionHintFor(StudioDimension d) {
  switch (d) {
    case StudioDimension.teeth:
      return '5–400 whole teeth';
    case StudioDimension.module:
      return 'm = d/z, metres per tooth';
    case StudioDimension.pitchDiameter:
      return 'm·z — drives every mesh';
    case StudioDimension.diameter:
      return 'Outside diameter of the shaft';
    case StudioDimension.bore:
      return 'Must be smaller than the pitch diameter';
    case StudioDimension.outer:
      return 'Bearing outside diameter';
    case StudioDimension.width:
      return 'Bearing width';
    case StudioDimension.length:
      return 'Overall length';
    case StudioDimension.bodyDiameter:
      return 'Motor body drawing size';
    case StudioDimension.crank:
      return 'Link 1 (ground → crank)';
    case StudioDimension.coupler:
      return 'Link 2 (coupler)';
    case StudioDimension.rocker:
      return 'Link 3 (rocker)';
    case StudioDimension.ground:
      return 'Link 4 — longest ≤ sum of the other three';
    case StudioDimension.rpm:
      return '0–20000 RPM, input only';
    case StudioDimension.arrangement:
      return 'open or crossed';
  }
}
