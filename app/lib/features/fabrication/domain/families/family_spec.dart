import '../allowances/allowance_rules.dart';
import 'cone_engine.dart';
import 'cylinder_engine.dart';
import 'eccentric_engine.dart';
import 'elbow_engine.dart';
import 'engine_api.dart';
import 'flange_engine.dart';
import 'hopper_engine.dart';
import 'square_round_engine.dart';
import 'tbranch_engine.dart';

/// Field kinds the shared editor renders.
enum FamilyFieldKind { length, angle, count }

/// One input field of a family editor (m41 variant).
class FamilyFieldSpec {
  const FamilyFieldSpec({
    required this.id,
    required this.label,
    required this.kind,
    this.unit = 'mm',
    this.help,
  });

  /// Canonical key — matches the engine's `request.canonical` entry.
  final String id;
  final String label;
  final FamilyFieldKind kind;

  /// Display unit for the entered value (`mm`, `°`, `pcs`). The editor
  /// converts to SI before calling the engine (engines are SI-only).
  final String unit;
  final String? help;
}

/// Everything the shared editor shell needs for one family: the engine to
/// call, the field list to render, the allowance rules to show, and honest
/// capability notes (a family may refuse patterns for documented reasons).
class FamilySpec {
  const FamilySpec({
    required this.familyId,
    required this.title,
    required this.blurb,
    required this.previewShape,
    required this.engine,
    required this.fields,
    this.defaultEntered = const <String, double>{},
    this.notes = const <String>[],
  });

  final String familyId;
  final String title;
  final String blurb;

  /// Identifier of the approved preview artwork / canvas shape
  /// (`cylinder`, `cone`, `elbow`, `offset`, `hopper`, `transition`,
  /// `branch`, `flange` — matches the master visual design shapes).
  final String previewShape;
  final FabricationEngine engine;
  final List<FamilyFieldSpec> fields;

  /// Example values (entered units) prefilled on first open of m41.
  final Map<String, double> defaultEntered;
  final List<String> notes;

  FabricationFamilyRules get rules => familyRulesById(familyId);
}

/// The eight Phase 04 families, in approved grid order (m40).
const List<FamilySpec> kFamilySpecs = <FamilySpec>[
  FamilySpec(
    familyId: 'cylinder',
    title: 'Cylinder',
    blurb: 'Rolled shell from a rectangle — exact development.',
    previewShape: 'cylinder',
    engine: CylinderEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'D', label: 'Diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'L', label: 'Length', kind: FamilyFieldKind.length),
      FamilyFieldSpec(
        id: 'seamAllowance',
        label: 'Seam allowance',
        kind: FamilyFieldKind.length,
        help: 'Weld lap added once to the development width.',
      ),
    ],
    defaultEntered: <String, double>{'D': 100, 'L': 200, 'seamAllowance': 0},
  ),
  FamilySpec(
    familyId: 'cone',
    title: 'Cone / reducer',
    blurb: 'Concentric reducer — exact radial-line sector.',
    previewShape: 'cone',
    engine: ConeEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'Dl', label: 'Large diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'Ds', label: 'Small diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'H', label: 'Height', kind: FamilyFieldKind.length),
    ],
    defaultEntered: <String, double>{'Dl': 300, 'Ds': 200, 'H': 250},
  ),
  FamilySpec(
    familyId: 'elbow',
    title: 'Elbow',
    blurb: 'Segmented bend — congruent mitered pieces.',
    previewShape: 'elbow',
    engine: ElbowEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'D', label: 'Pipe diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'Rc', label: 'Centreline radius', kind: FamilyFieldKind.length),
      FamilyFieldSpec(
        id: 'beta',
        label: 'Bend angle',
        kind: FamilyFieldKind.angle,
        unit: '°',
      ),
      FamilyFieldSpec(
        id: 'N',
        label: 'Segments',
        kind: FamilyFieldKind.count,
        unit: 'pcs',
      ),
    ],
    defaultEntered: <String, double>{'D': 100, 'Rc': 150, 'beta': 90, 'N': 4},
  ),
  FamilySpec(
    familyId: 'eccentric',
    title: 'Offset reducer',
    blurb: 'Eccentric transition — triangulated unfold with bounds.',
    previewShape: 'offset',
    engine: EccentricEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'Dl', label: 'Large diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'Ds', label: 'Small diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'H', label: 'Height', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'offset', label: 'Offset', kind: FamilyFieldKind.length),
    ],
    defaultEntered: <String, double>{'Dl': 300, 'Ds': 200, 'H': 250, 'offset': 50},
  ),
  FamilySpec(
    familyId: 'hopper',
    title: 'Hopper',
    blurb: 'Four trapezoid panels — exact per-panel development.',
    previewShape: 'hopper',
    engine: HopperEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'topW', label: 'Top width', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'topD', label: 'Top depth', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'outletW', label: 'Outlet width', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'outletD', label: 'Outlet depth', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'H', label: 'Height', kind: FamilyFieldKind.length),
    ],
    defaultEntered: <String, double>{
      'topW': 400,
      'topD': 400,
      'outletW': 300,
      'outletD': 300,
      'H': 250,
    },
  ),
  FamilySpec(
    familyId: 'squareRound',
    title: 'Square-to-round',
    blurb: 'Transition shell — inputs validated; flat pattern refused at v1.',
    previewShape: 'transition',
    engine: SquareRoundEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'square', label: 'Square side', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'D', label: 'Round diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'H', label: 'Height', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'offset', label: 'Offset', kind: FamilyFieldKind.length),
    ],
    defaultEntered: <String, double>{'square': 400, 'D': 300, 'H': 310, 'offset': 0},
    notes: <String>[
      'Flat pattern generation for this family is unavailable in this build '
          '— the engine refuses honestly after validating the inputs; the '
          '3-D reference mesh and exact surface area remain available.',
    ],
  ),
  FamilySpec(
    familyId: 'tbranch',
    title: 'T-branch',
    blurb: 'Branch pipe saddle-cut to the main — exact development.',
    previewShape: 'branch',
    engine: TBranchEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'mainD', label: 'Main pipe diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'branchD', label: 'Branch diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(
        id: 'angle',
        label: 'Intersection angle',
        kind: FamilyFieldKind.angle,
        unit: '°',
      ),
      FamilyFieldSpec(id: 'offset', label: 'Offset', kind: FamilyFieldKind.length),
    ],
    defaultEntered: <String, double>{
      'mainD': 100,
      'branchD': 60,
      'angle': 90,
      'offset': 0,
    },
  ),
  FamilySpec(
    familyId: 'flange',
    title: 'Flange',
    blurb: 'Bolt-circle plate layout — exact circles, no code tables.',
    previewShape: 'flange',
    engine: FlangeEngine(),
    fields: <FamilyFieldSpec>[
      FamilyFieldSpec(id: 'OD', label: 'Outer diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'bore', label: 'Bore diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'PCD', label: 'Pitch circle diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(id: 'holeD', label: 'Hole diameter', kind: FamilyFieldKind.length),
      FamilyFieldSpec(
        id: 'count',
        label: 'Hole count',
        kind: FamilyFieldKind.count,
        unit: 'pcs',
      ),
    ],
    defaultEntered: <String, double>{
      'OD': 100,
      'bore': 50,
      'PCD': 75,
      'holeD': 11,
      'count': 6,
    },
  ),
];

FamilySpec? familySpecById(String familyId) {
  for (final FamilySpec s in kFamilySpecs) {
    if (s.familyId == familyId) return s;
  }
  return null;
}

/// Engines keyed by family id — used by saved designs and previews that
/// already hold a family id.
FabricationEngine? engineForFamily(String familyId) =>
    familySpecById(familyId)?.engine;
