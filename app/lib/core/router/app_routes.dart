/// Route names and paths, in one place.
///
/// Batch 1 implements Home plus honest intermediate destinations.
///
/// Batch 2 implements the Tools dashboard and six dedicated module routes. Each
/// module route resolves to the same shared [ToolModuleScreen] with different
/// data — a real screen that states plainly what does not exist yet, never a
/// fake feature.
///
/// **Path stability.** `/tools` and the three Batch 1 reserved paths
/// (`/tools/bearing-finder`, `/tools/calculators`, `/tools/fabrication-studio`,
/// `/tools/machine-doctor`) keep their values. Three of the six new module paths
/// deliberately reuse a reserved path, because those four were reserved for
/// exactly these tools and a bookmark must not break:
///
///   * `/tools/calculators`         → Calculators
///   * `/tools/fabrication-studio`  → Fabrication Tools
///   * `/tools/machine-doctor`      → Materials Library?
///
/// The last one is the exception and is **not** reused: Machine Doctor appears
/// nowhere in the six approved tiles, and pointing that URL at Materials Library
/// would be a silent lie about what the path means. `/tools/machine-doctor` stays
/// reserved and unregistered — no screen, so it cannot be reached by accident.
library;

abstract final class AppRoutes {
  // Implemented in Batch 1.
  static const String home = '/';
  static const String projects = '/projects';
  static const String tools = '/tools';
  static const String library = '/library';

  /// Design Studio (Phase 09): the Library category plus its three
  /// advanced-workspace routes (editor, motion readout, export).
  static const String designStudio = '/library/studio';
  static const String designStudioEdit = '/library/studio/edit';
  static const String designStudioMotion = '/library/studio/motion';
  static const String designStudioExport = '/library/studio/export';
  static const String settings = '/settings';

  /// Settings destinations. Each is a pushed route on top of the shell, so the
  /// system back gesture returns to Settings.
  static const String settingsUnits = '/settings/units';
  static const String settingsData = '/settings/data';
  static const String settingsExport = '/settings/export';
  static const String settingsAbout = '/settings/about';

  /// The optional two-screen welcome. A top-level route outside the shell: it is
  /// not a tab, has no bottom navigation, and cannot be returned to once
  /// completed.
  static const String onboarding = '/welcome';
  static const String notifications = '/notifications';

  /// Global search, Batch 5. A pushed route on top of the shell: the Home
  /// search pill opens it pre-filled, and Back returns to Home with what the
  /// user had typed still in the pill.
  static const String search = '/search';

  /// Task-card destinations. `findPart` is Phase 02: it opens the shared
  /// Identify system (an alias of [identify], so a Phase 01 bookmark keeps
  /// working). The other two remain honest placeholders.
  static const String findPart = '/find-part';
  static const String fabricate = '/fabricate';
  static const String diagnose = '/diagnose';

  // ── Phase 02: Mechanical Parts Finder ─────────────────────────────────────
  //
  // One shared system: Home's Find a Part, Tools' Part Identifier, the
  // identify dashboard and global search all land here. Every path lives
  // inside the shell (bottom bar visible, Tools highlighted — the approved
  // finder references show the bar with Tools active).

  static const String identify = '/identify';
  static const String identifyBearings = '$identify/bearings';
  static const String identifyFasteners = '$identify/fasteners';
  static const String identifyFastenerReference =
      '$identify/fasteners/reference';
  static const String identifySeals = '$identify/seals';
  static const String identifyBelts = '$identify/belts';
  static const String identifyFittings = '$identify/fittings';
  static const String identifyScan = '$identify/scan';
  static const String identifyResults = '$identify/results';
  static const String identifyCompare = '$identify/compare';

  /// Detail route prefix; the record id follows as the path parameter.
  static const String identifyPart = '$identify/part';

  /// Absolute detail path for a catalogue record id.
  static String identifyPartPath(String id) => '$identify/part/$id';

  // ── Batch 2: the six Tools modules ────────────────────────────────────────
  //
  // Order here mirrors the dashboard order. Each is a distinct path so a link,
  // a bookmark or a restored navigation stack lands on the right module.

  static const String toolCalculators = '/tools/calculators';
  static const String toolPartIdentifier = '/tools/part-identifier';

  /// Reuses the Batch 1 reserved path.
  static const String toolFabrication = '/tools/fabrication-studio';

  static const String toolCuttingOptimizer = '/tools/cutting-optimizer';
  static const String toolCuttingSetup =
      '/tools/cutting-optimizer/setup';
  static const String toolCuttingRun = '/tools/cutting-optimizer/run';
  static const String toolCuttingCompare =
      '/tools/cutting-optimizer/compare';
  static const String toolCuttingStock =
      '/tools/cutting-optimizer/stock';
  static const String toolMaterials = '/tools/materials-library';
  static const String toolViewer3d = '/tools/3d-viewer';
  // Phase 08
  static const String viewer3dModel = '$toolViewer3d/viewer';
  static const String modelDetails = '$toolViewer3d/details';
  static const String drawingMeasurement = '/tools/drawing-measurement';
  static const String toolPolygonNesting =
      '/tools/cutting-optimizer/polygon-nesting';

  // ── Phase 03: engineering tools & materials ───────────────────────────────
  //
  // Children of the Tools routes above: the one calculator template, its
  // history, the custom formula library, and the material record screens.
  // Ids are path parameters so a bookmark to a calculator or a grade lands
  // on the right record. `compare` is a static path and must be registered
  // before `:id` so it is never captured as a material id.

  static const String toolCalculatorDetail = '/tools/calculators/:id';
  static const String toolCalculatorHistory =
      '/tools/calculators/:id/history';
  static const String toolFormulas = '/tools/formulas';
  static const String toolMaterialCompare =
      '/tools/materials-library/compare';
  static const String toolMaterialDetail = '/tools/materials-library/:id';

  /// Absolute detail path for a calculator id.
  static String calculatorDetail(String id) => '/tools/calculators/$id';

  /// Absolute history path for a calculator id.
  static String calculatorHistory(String id) =>
      '/tools/calculators/$id/history';

  /// Absolute detail path for a material record id.
  static String materialDetail(String id) => '/tools/materials-library/$id';

  // ── Batch 3: Projects ─────────────────────────────────────────────────────
  //
  // The dashboard reuses the Batch 1 path, so an existing bookmark to
  // `/projects` now opens the real screen instead of the placeholder. The three
  // child routes are new paths beneath it; the id is a path parameter, so a
  // project's URL is stable and can be linked later.

  static const String projectCreate = '$projects/new';
  static const String projectDetail = '$projects/:id';
  static const String projectEdit = '$projects/:id/edit';

  /// Absolute detail path for a project id.
  static String projectDetailPath(String id) => '$projects/$id';

  /// Absolute edit path for a project id.
  static String projectEditPath(String id) => '$projects/$id/edit';

  // ── Phase 04: Fabrication Studio ─────────────────────────────────────────
  //
  // m40 lives on the reserved Batch 2 path [toolFabrication] (the tile keeps
  // working, the bookmark keeps working). The editor and its sub-screens are
  // children: `f/:familyId` plus the 2D / 3D / details / BOM / export /
  // drawing routes. Absolute builders are functions because the family id is a
  // path parameter.

  static const String fabricationFamily = '$toolFabrication/f';

  /// Absolute path to a family's editor (m41).
  static String fabricationFamilyPath(String familyId) =>
      '$toolFabrication/f/$familyId';

  /// Absolute path to a family sub-screen.
  static String fabricationSubPath(String familyId, String sub) =>
      '$toolFabrication/f/$familyId/$sub';

  static String fabricationPreview(String familyId) =>
      fabricationSubPath(familyId, 'preview');
  static String fabricationPreview3d(String familyId) =>
      fabricationSubPath(familyId, 'preview3d');
  static String fabricationDetails(String familyId) =>
      fabricationSubPath(familyId, 'details');
  static String fabricationBom(String familyId) =>
      fabricationSubPath(familyId, 'bom');
  static String fabricationExport(String familyId) =>
      fabricationSubPath(familyId, 'export');
  static String fabricationDrawing(String familyId) =>
      fabricationSubPath(familyId, 'drawing');

  // ── Phase 06: quotations, customers, inventory, reports ───────────────────
  //
  // Pushed on top of the shell (no new nav tabs — decision: management
  // destinations are reached from Settings, Home and global search).

  static const String customers = '/customers';
  static const String customerNew = '/customers/new';
  static const String customerDetail = '/customers/:id';
  static const String customerEditPath = '/customers/:id/edit';

  static const String quotes = '/quotes';
  static const String quotePreviewPath = '/quotes/:id';
  static const String quoteEditPath = '/quotes/:id/edit';
  static const String quoteLinePath = '/quotes/:id/line';

  static const String invoiceEditPath = '/invoices/:id';

  static const String inventory = '/inventory';
  static const String inventoryNew = '/inventory/new';
  static const String stockItemPath = '/inventory/:id';
  static const String stockMovePath = '/inventory/:id/move';

  static const String settingsWorkshop = '/settings/workshop';
  static const String settingsReports = '/settings/reports';

  // ── Still reserved, still unregistered ────────────────────────────────────
  //
  // Nothing navigates to these and no screen is registered for them, so they
  // cannot be reached by accident. Kept as named constants so the reservation is
  // visible rather than a mysterious URL in a document.

  /// Reserved for the bearing finder. The Parts batch registers this when the
  /// catalogue exists; today Part Identifier covers the intent at
  /// [toolPartIdentifier].
  static const String bearingFinder = '/tools/bearing-finder';

  /// Reserved for Machine Doctor. **Deliberately not remapped**: no tile in this
  /// batch is Machine Doctor, so assigning this path to one would misdescribe
  /// it.
  static const String machineDoctor = '/tools/machine-doctor';

  // Phase 07 — Machine Doctor & Service Manager (all under the reserved
  // machine-doctor base so the module keeps one address space).
  static const String machineList = '$machineDoctor/machines';
  static const String machineNew = '$machineList/new';
  static const String machineDetailPath = '$machineList/:id';
  static const String machineEditPath = '$machineList/:id/edit';
  static const String faultTree = '$machineDoctor/fault-tree';
  static const String causesPath = '$faultTree/causes/:id';
  static const String machineScan = '$machineDoctor/scan';
  static const String serviceLog = '$machineDoctor/service-log';
  static const String inspection = '$machineDoctor/inspection';
  static const String reminders = '$machineDoctor/reminders';
  static const String errorCodes = '$machineDoctor/error-codes';
  static const String serviceHistory = '$machineDoctor/service-history';
  static const String nameplate = '$machineDoctor/nameplate';
}
