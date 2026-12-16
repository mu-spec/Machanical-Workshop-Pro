/// The six Tools modules and everything that describes them.
///
/// One record per module, because five things must never drift apart: the tile
/// name, the descriptor under it, the artwork file, the optical scale applied to
/// that artwork, and the honest statement shown on the module's own screen.
///
/// ## Artwork provenance
///
/// Every [assetPath] below is a **pre-existing** file taken from the project's
/// own asset library. Nothing here was drawn, generated or upscaled for this
/// batch. The chain of custody, the byte counts and the SHA-256 of each file are
/// recorded in `docs/final-design/tools-tiles/selected-artwork.csv`.
///
/// **Rights review is outstanding on all six.** The asset manifests mark each of
/// them "AI-generated decorative candidate; owner review and technical/rights
/// review pending". Owner visual approval of the composition does not clear
/// rights, and these files must not be published until that review happens. The
/// requirement is restated in `tool_artwork_provenance` below so it travels with
/// the code rather than living only in a document.
///
/// ## Optical scale
///
/// The six files arrive at two resolutions (256px and 512px) and with very
/// different visual weight: measured total alpha mass runs from 35.4% to 50.1%
/// of the frame. Fitting all six into equal boxes would make the dense
/// calculator plate read heavier than the sparse exploded assembly — the exact
/// defect the owner rejected in Phase 00 when the motor read small.
///
/// [artworkScale] therefore equalises **alpha mass**, not bounding box. The
/// derivation, per file:
///
///     normalised mass  = (size / 256) * sqrt(MASS_TARGET / actual_alpha_mass)
///     artworkScale     = normalised mass / mean of all six
///
/// with MASS_TARGET = 43913 (the mass a 256px tile reaches at the 6% breathing
/// room used in the approved design presentation). The result is a multiplier
/// around 1.0 for every tile, so no file is displayed more than ~10% away from
/// its natural size — which is why sharpness survives. These are measurements,
/// not preferences; `test/features/tools/tools_artwork_test.dart` re-derives
/// them from the shipped bytes.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/widgets.dart';

/// The documented provenance rule for every Tools tile asset.
///
/// Kept as a constant, not a comment, so the rights gate is assertable in tests
/// and cannot be deleted as dead prose. This is the rights-review gate, recorded
/// where engineers will actually meet it.
///
/// **This is internal documentation, not UI copy.** The owner ruled that
/// rights-review notes belong in project documentation rather than on
/// customer-facing screens, so nothing renders this string: the module screens
/// show only the tool's name, illustration, planned capabilities and honest
/// availability. The record is kept in code because it is a release gate that
/// must not be lost, and mirrored in
/// `docs/final-design/tools-tiles/README.md` and `docs/phase-01/batch-2-report.md`
/// for anyone reading the project without the source.
const String toolArtworkProvenance =
    'Artwork is existing project-library imagery, not generated for this batch. '
    'No file was upscaled or re-encoded. Rights review is outstanding on all six '
    'and must be completed before public release. This note is internal: it is '
    'deliberately not rendered on any customer-facing screen.';

/// Alpha-mass target used to derive [ToolModule.artworkScale].
///
/// The mass a 256px frame reaches with 6% breathing room, taken from the
/// approved design presentation (`docs/final-design/tools-tiles/`).
const double kToolArtworkMassTarget = 43913;

@immutable
class ToolModule {
  const ToolModule({
    required this.id,
    required this.name,
    required this.descriptor,
    required this.assetPath,
    required this.artworkScale,
    required this.semanticsLabel,
    required this.phase,
    required this.capabilities,
    required this.availability,
  });

  /// Stable identifier. Used for route names, widget keys and semantics, so it
  /// must never be renamed casually.
  final String id;

  /// The module title, exactly as it appears on the tile and on the module
  /// screen. These are the six names the owner approved, in the approved order.
  final String name;

  /// One short line under the name. Two to four words, separated by middots, so
  /// it stays readable when it wraps to two lines at 320dp or at 200% text.
  final String descriptor;

  /// Path inside the Flutter bundle. Registered by the `assets/images/tools/`
  /// directory entry in `pubspec.yaml`.
  final String assetPath;

  /// Optical size multiplier, derived from measured alpha mass. See the library
  /// doc comment above for the formula.
  final double artworkScale;

  /// Spoken description of the artwork for screen readers.
  final String semanticsLabel;

  /// The implementation phase this module belongs to, per `docs/product/PRD.md`.
  /// Shown on the module screen so the reader can see this is sequencing, not a
  /// broken feature.
  final String phase;

  /// What the module will actually do once its engine and review exist. Rendered
  /// under an explicit "Planned" heading — never as if it worked today.
  final List<String> capabilities;

  /// Why the module cannot work yet, in one or two plain sentences. This is the
  /// honest-unavailable statement the owner required.
  final String availability;

  /// The six modules, in the **fixed order** the owner specified. The order is
  /// part of the design: row one is the three identify/calculate tools, row two
  /// is the three fabrication/library tools, ending on the 3D viewer.
  static const List<ToolModule> all = <ToolModule>[
    ToolModule(
      id: 'calculators',
      name: 'Calculators',
      descriptor: 'Gear ratio · torque · speed',
      assetPath: 'assets/images/tools/engineering-calculator.webp',
      artworkScale: 0.923,
      semanticsLabel: 'Engineering calculator',
      phase: 'Phase 03',
      capabilities: <String>[
        'Gear ratio and output speed',
        'Torque, power and pulley speed',
        'Weight, volume and pressure',
        'Fits and tolerances',
      ],
      availability: 'Fourteen calculators are open, each with its own cited '
          'formula, stated assumptions and an independent reference fixture. '
          'Everything here is source-reviewed, not signed off by a named '
          'reviewer, and results that rest on idealisations say so next to '
          'the number. Presets and history keep the inputs, units and '
          'formula version that produced a result.',
    ),
    ToolModule(
      id: 'part-identifier',
      name: 'Part Identifier',
      descriptor: 'Bearings · fasteners · seals',
      assetPath: 'assets/images/tools/part-identifier.webp',
      artworkScale: 0.945,
      semanticsLabel: 'Open ball bearing',
      phase: 'Phase 02',
      capabilities: <String>[
        'Bearing search by designation or bore and OD',
        'Fastener and thread identification',
        'Seal and belt profiles',
        'Candidate comparison, never blanket equivalence',
      ],
      availability: 'Now backed by the bundled, source-reviewed catalogue — '
          'the loaded bundle states exactly which families and records are '
          'compiled, and families without verified records stay unavailable '
          'rather than guessed. On-device OCR capture remains unavailable '
          '(no safely integrable bundled reader yet); manual entry with '
          'confirmation is the working path.',
    ),
    ToolModule(
      id: 'fabrication',
      name: 'Fabrication Tools',
      descriptor: 'Flat patterns · transitions',
      assetPath: 'assets/images/tools/fabrication-tools.webp',
      artworkScale: 1.022,
      semanticsLabel: 'Stacked sheet-metal plates',
      phase: 'Phase 04',
      capabilities: <String>[
        'Cylinders, cones and reducers',
        'Segmented elbows and T-branches',
        'True-scale flat patterns',
        'DXF and scale-correct PDF export',
      ],
      availability: 'Each pattern family is released only after its geometry is '
          'checked against independent CAD. None has passed that check, so no '
          'development is generated here.',
    ),
    ToolModule(
      id: 'cutting-optimizer',
      name: 'Cutting Optimizer',
      descriptor: '1D and 2D nesting · kerf',
      assetPath: 'assets/images/tools/cutting-optimizer.webp',
      artworkScale: 1.039,
      semanticsLabel: 'Cutting layout marked on stock',
      phase: 'Phase 05',
      capabilities: <String>[
        '1D cutting for pipe, rod and bar',
        '2D sheet layouts',
        'Kerf, end trim and reusable offcuts',
        'Feasible plans, with unplaced parts reported',
      ],
      availability: 'Ships with a deterministic 1D/2D solver: every plan '
          'passes an independent feasibility check before it is shown, '
          'incomplete layouts list their unplaced pieces, and no '
          'optimality claim is made — results are bounded heuristic '
          'layouts with material-conservation checks. Stock is only ever '
          'deducted by explicit accepted actions, never by the optimizer.',
    ),
    ToolModule(
      id: 'materials',
      name: 'Materials Library',
      descriptor: 'Grades · density · strength',
      assetPath: 'assets/images/tools/materials-library.webp',
      artworkScale: 0.974,
      semanticsLabel: 'Square hollow steel sections',
      phase: 'Phase 03',
      capabilities: <String>[
        'Grade and condition',
        'Density, strength and hardness',
        'Temperature limits and caveats',
        'Compare grades side by side',
      ],
      availability: 'Seven source-reviewed grade records with per-figure '
          'basis — a minimum is never shown as a typical value and a typical '
          'never as a minimum — each with cited sources and usage caveats. '
          'Compare up to three grades side by side and link a grade to saved '
          'stock or a project. This is reference data, not signed-off design '
          'allowables.',
    ),
    ToolModule(
      id: 'viewer3d',
      name: '3D Viewer',
      descriptor: 'Orbit · exploded views',
      assetPath: 'assets/images/tools/exploded-assembly.webp',
      artworkScale: 1.097,
      semanticsLabel: 'Exploded ball bearing assembly',
      phase: 'Phase 08',
      capabilities: <String>[
        'Orbit, pan and zoom',
        'Exploded and section views',
        'Reviewed GLB model library',
        'Fully offline',
      ],
      availability: 'The viewer needs a reviewed GLB model set and profiling on a '
          'reference device. No models have passed review, so there is nothing '
          'to open. The tile artwork is an illustration of an exploded assembly, '
          'not interactive geometry.',
    ),
  ];

  /// Resolves a module by its route id. Returns null rather than throwing so a
  /// stale deep link cannot crash the screen.
  static ToolModule? byId(String id) {
    for (final ToolModule module in all) {
      if (module.id == id) return module;
    }
    return null;
  }
}
