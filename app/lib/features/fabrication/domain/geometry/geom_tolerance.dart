/// Numerical tolerances for the fabrication geometry engine.
///
/// Two distinct classes, kept separate on purpose:
///
///  * **Numerical tolerances** — floating-point equality and closure in
///    canonical SI units. They exist so exact analytical geometry can be
///    recognised as exact; they never describe a manufacturing capability.
///  * **Manufacturing tolerances** — what a cutting process is assumed to
///    hold when the app validates a pattern as "closed enough to cut".
///    These are stated assumptions, not measured process capability, and
///    the pattern details screen repeats them next to the result.
library;

/// Linear equality for coordinates in metres (double precision at the
/// magnitudes we handle: ≤ a few metres, so ~1e-9 m is far below any
/// drawing feature).
const double kGeomLinearEps = 1e-9;

/// Contour closure for *mathematical* validity: the chain must close to
/// within this to be considered a closed contour at all.
const double kClosureEps = 1e-6; // 1 µm

/// Contour closure assumed sufficient for *manufacturing* output: the
/// exported outline must close within 0.1 mm — a stated assumption about
/// shop cutting accuracy, disclosed with every valid pattern.
const double kManufacturingClosureM = 0.0001; // 0.1 mm

/// Area below which a contour is treated as degenerate (m²): 1e-12 m² =
/// 1 µm² — zero for any real pattern.
const double kDegenerateAreaEps = 1e-12;

/// Angular equality in radians (~6e-5°).
const double kAngularEps = 1e-9;

/// Relative tolerance for dimensionless comparisons.
const double kRelativeEps = 1e-12;

/// Default chordal error target for preview tessellation (metres):
/// 0.05 mm — invisible on screen, disclosed when exported as sampled.
const double kTessellationTargetM = 5e-5;

/// Maximum sampled vertices a single contour may carry in one preview
/// frame — bounds memory and paint cost on low-end devices.
const int kMaxSampledVertices = 4096;

/// Undo/redo history bound (committed input snapshots, never geometry).
const int kMaxUndoDepth = 20;
