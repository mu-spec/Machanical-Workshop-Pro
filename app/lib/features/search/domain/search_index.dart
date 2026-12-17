/// Global search: the index, the query, and the honest boundary of what exists.
///
/// **Search only what the app actually has.** Today that is three things:
///
///  * **Projects** — the user's own saved records, from SQLite.
///  * **Tools** — the six module destinations (const, below) plus the
///    Phase 03 calculator, formula and material records, which the caller
///    contributes through `buildSearchIndex(extraEntries: …)` because
///    those registries are code, not constants.
///  * **Destinations** — Home, Tools, Projects, Library, Settings and the
///    Settings sub-screens: real, reachable places.
///
/// It is **not** a parts catalogue. There are no bearings and no standards
/// records — those are Phase 02 catalogue data and belong to the Identify
/// system, not this index. The `Parts` filter segment is kept because the
/// approved design has it, and it returns a truthful explanation rather
/// than a fabricated list.
///
/// The static half is a plain, augmentable list rather than a switch
/// statement: a later phase adds a source by adding entries to
/// [SearchSource] and nothing else changes. That extensibility is the
/// point — search must not need re-architecting when the next real
/// catalogue lands.
library;

/// Which group a result belongs to.
///
/// The filter row has four segments — All, Tools, Parts, Projects — while the
/// results themselves have one more bucket than the filters name: app
/// destinations. "Settings" is a reachable place, not a tool and not a project,
/// and filing it under Tools would make the Tools segment lie about what is in
/// it. Destinations therefore appear under **All** only, under their own heading.
/// Tools means the tool modules and the Phase 03 calculator and material
/// records — navigable tool content and nothing else.
enum SearchCategory {
  tools,
  parts,
  projects,
  destinations,
}

/// A single searchable item.
///
/// [keywords] exist for discoverability without changing what is shown: a user
/// who types "backup" should find the Data & Storage destination even though its
/// title does not contain the word. Keywords are never displayed as results.
class SearchEntry {
  const SearchEntry({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.keywords,
    required this.route,
    this.routeName,
    this.pathParameters = const <String, String>{},
  });

  final SearchCategory category;
  final String title;
  final String subtitle;
  final List<String> keywords;

  /// Where activating the result goes.
  final String route;

  /// When set, the result is navigated by name (a pushed destination);
  /// otherwise by path (a shell destination).
  final String? routeName;

  final Map<String, String> pathParameters;

  /// Whether this entry matches [query], case-insensitively.
  bool matches(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (title.toLowerCase().contains(q)) return true;
    if (subtitle.toLowerCase().contains(q)) return true;
    return keywords.any((String k) => k.toLowerCase().contains(q));
  }
}

/// The static half of the index — tools and destinations. Projects come from the
/// database and are added by [buildSearchIndex].
///
/// Kept in one place so every entry is reviewable: there is no hidden generation
/// of results, and no entry here can appear from nowhere.
const List<SearchEntry> kStaticSearchEntries = <SearchEntry>[
  // ── Phase 08 ─────────────────────────────────────────────────────────────
  SearchEntry(
    category: SearchCategory.tools,
    title: '3D Models',
    subtitle: 'Browse licensed verified-scale models',
    keywords: <String>['model', '3d', 'glb', 'viewer', 'library'],
    route: '/tools/3d-viewer',
    routeName: 'tool-viewer3d',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: '3D Viewer',
    subtitle: 'View and inspect mechanical components',
    keywords: <String>['viewer', 'orbit', 'explode', 'measure', 'layers'],
    route: '/tools/3d-viewer/viewer',
    routeName: 'viewer3dModel',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Drawing & Measurement',
    subtitle: 'Calibrated drawing and photo annotation',
    keywords: <String>['drawing', 'pdf', 'photo', 'calibration',
      'annotation', 'measure'],
    route: '/tools/drawing-measurement',
    routeName: 'drawingMeasurement',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Irregular Nesting',
    subtitle: 'Polygonal sheet nesting with real outlines',
    keywords: <String>['nesting', 'polygon', 'irregular', 'sheet',
      'kerf', 'nest'],
    route: '/tools/cutting-optimizer/polygon-nesting',
    routeName: 'polygonNesting',
  ),

  // ── Tools: the six module destinations ───────────────────────────────────
  // Subtitles describe what the module *is*, never a claim that it produces a
  // result. The module screens themselves state their own availability.
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Calculators',
    subtitle: 'Engineering calculators',
    keywords: <String>['calculator', 'calculation', 'math', 'formula'],
    route: '/tools/calculators',
    routeName: 'tool-calculators',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Part Identifier',
    subtitle: 'Identify a mechanical part',
    keywords: <String>['identify', 'part', 'bearing', 'fastener', 'thread'],
    route: '/tools/part-identifier',
    routeName: 'tool-part-identifier',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Fabrication Studio',
    subtitle: 'Patterns, allowances and bills of materials',
    keywords: <String>['fabrication', 'pattern', 'bend', 'allowance', 'bom'],
    route: '/tools/fabrication-studio',
    routeName: 'tool-fabrication',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Cutting Optimizer',
    subtitle: 'Stock cutting layouts',
    keywords: <String>['cutting', 'cut', 'stock', 'optimizer', 'nesting'],
    route: '/tools/cutting-optimizer',
    routeName: 'tool-cutting-optimizer',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Materials Library',
    subtitle: 'Material properties and grades',
    keywords: <String>['material', 'materials', 'steel', 'aluminium', 'alloy'],
    route: '/tools/materials-library',
    routeName: 'tool-materials',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: '3D Viewer',
    subtitle: 'Explore mechanical components in 3D',
    keywords: <String>['3d', 'viewer', 'model', 'assembly', 'exploded'],
    route: '/tools/3d-viewer',
    routeName: 'tool-viewer3d',
  ),

  // ── Destinations ─────────────────────────────────────────────────────────
  // Reachable places. Shown under "All" under their own heading; not part of
  // the Tools segment, because a screen is not a tool.
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Home',
    subtitle: 'Dashboard and recent projects',
    keywords: <String>['home', 'dashboard', 'start'],
    route: '/',
    routeName: 'home',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Tools',
    subtitle: 'All workshop tools',
    keywords: <String>['tools', 'utilities'],
    route: '/tools',
    routeName: 'tools',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Projects',
    subtitle: 'All saved projects',
    keywords: <String>['projects', 'jobs', 'records'],
    route: '/projects',
    routeName: 'projects',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Library',
    subtitle: 'Reference material and saved references',
    keywords: <String>['library', 'reference', 'references'],
    route: '/library',
    routeName: 'library',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Design Studio',
    subtitle: 'Assemblies, motion simulation and BOM',
    keywords: <String>[
      'studio', 'assembly', 'assemblies', 'gear', 'belt', 'linkage',
      'simulation', 'kinematics', 'bom'
    ],
    route: '/library/studio',
    routeName: 'designStudio',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Motion readout',
    subtitle: 'Speeds, ratios and displacement from the engine',
    keywords: <String>[
      'motion', 'rpm', 'ratio', 'speed', 'displacement', 'graph'
    ],
    route: '/library/studio/motion',
    routeName: 'motionReadout',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Assembly export',
    subtitle: 'Project file, diagram, BOM and motion CSV',
    keywords: <String>[
      'export', 'bom', 'diagram', 'csv', 'project file', 'pdf'
    ],
    route: '/library/studio/export',
    routeName: 'assemblyExport',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Settings',
    subtitle: 'Units, data and storage, about',
    keywords: <String>['settings', 'preferences', 'options'],
    route: '/settings',
    routeName: 'settings',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Units',
    subtitle: 'Measurement system preference',
    keywords: <String>['units', 'metric', 'imperial', 'measurement'],
    route: '/settings/units',
    routeName: 'settingsUnits',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Data & Storage',
    subtitle: 'Back up and restore your projects',
    keywords: <String>['data', 'storage', 'backup', 'restore', 'export'],
    route: '/settings/data',
    routeName: 'settingsData',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Export & Reports',
    subtitle: 'PDF and CSV reports from saved data',
    keywords: <String>['export', 'reports', 'pdf', 'csv', 'report'],
    route: '/settings/reports',
    routeName: 'settingsReports',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Workshop',
    subtitle: 'Identity, quotation defaults, document numbering',
    keywords: <String>['workshop', 'profile', 'identity', 'numbering',
        'quote defaults', 'tax id'],
    route: '/settings/workshop',
    routeName: 'settingsWorkshop',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Customers',
    subtitle: 'Local customer records',
    keywords: <String>['customers', 'customer', 'contact', 'client'],
    route: '/customers',
    routeName: 'customers',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Inventory',
    subtitle: 'Stock items, thresholds, movement ledger',
    keywords: <String>['inventory', 'stock', 'ledger', 'movement',
        'threshold', 'bin', 'supplier'],
    route: '/inventory',
    routeName: 'inventory',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Quotations',
    subtitle: 'Drafts, issued quotes and their history',
    keywords: <String>['quotation', 'quote', 'quotation list', 'issued',
        'draft'],
    route: '/quotes',
    routeName: 'quotes',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'About',
    subtitle: 'App information and licences',
    keywords: <String>['about', 'version', 'licence', 'license', 'legal'],
    route: '/settings/about',
    routeName: 'settingsAbout',
  ),

  // ── Phase 07: Machine Doctor destinations (All segment only) ────────────
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Machine Doctor',
    subtitle: 'Symptom checks, inspections and maintenance guidance',
    keywords: <String>['machine', 'doctor', 'diagnose', 'fault', 'symptom',
        'troubleshoot', 'maintenance'],
    route: '/tools/machine-doctor',
    routeName: 'machineDoctor',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Machines',
    subtitle: 'Equipment records and service due dates',
    keywords: <String>['machine', 'equipment', 'fleet', 'asset', 'service due'],
    route: '/tools/machine-doctor/machines',
    routeName: 'machineList',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Maintenance reminders',
    subtitle: 'Local service reminders and schedules',
    keywords: <String>['reminder', 'schedule', 'due', 'notification',
        'interval'],
    route: '/tools/machine-doctor/reminders',
    routeName: 'reminders',
  ),
  SearchEntry(
    category: SearchCategory.destinations,
    title: 'Error-code finder',
    subtitle: 'Manufacturer code lookup (verified records only)',
    keywords: <String>['error', 'code', 'fault code', 'alarm', 'manufacturer'],
    route: '/tools/machine-doctor/error-codes',
    routeName: 'errorCodes',
  ),
];

/// One project, flattened to what search needs.
///
/// Deliberately not the domain [Project]: search results carry a title, a status
/// line and a route, and nothing else. Keeping the type this small means the
/// search layer cannot accidentally grow into a second source of project truth.
class SearchableProject {
  const SearchableProject({
    required this.id,
    required this.name,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final DateTime updatedAt;
}

/// The outcome of a query, already split for display.
class SearchResults {
  const SearchResults({
    required this.tools,
    required this.parts,
    required this.projects,
    required this.destinations,
  });

  final List<SearchEntry> tools;

  /// Screens and settings destinations. Shown under All, never under Tools.
  final List<SearchEntry> destinations;

  /// Always empty today. Present so the UI and the tests have a real shape to
  /// render an honest explanation against rather than a special case.
  final List<SearchEntry> parts;

  final List<SearchEntry> projects;

  int get total =>
      tools.length + parts.length + projects.length + destinations.length;

  bool get isEmpty => total == 0;
}

/// Builds the search index from the static entries, [projects] and the
/// caller's [extraEntries].
///
/// Projects are the only database-backed entries. Their subtitle shows a
/// status derived from the record itself, never a fabricated one.
/// [extraEntries] carries the Phase 03 registry entries (see
/// `features/tools/domain/search_entries.dart`); it defaults to empty so
/// the static half can be tested on its own.
List<SearchEntry> buildSearchIndex(
  List<SearchableProject> projects, {
  List<SearchEntry> extraEntries = const <SearchEntry>[],
}) {
  final List<SearchEntry> projectEntries = projects.map((SearchableProject p) {
    return SearchEntry(
      category: SearchCategory.projects,
      title: p.name,
      subtitle: 'Project',
      keywords: <String>['project', p.name],
      route: '/projects/${p.id}',
      routeName: 'projectDetail',
      pathParameters: <String, String>{'id': p.id},
    );
  }).toList();

  return <SearchEntry>[
    ...projectEntries,
    ...extraEntries,
    ...kStaticSearchEntries,
  ];
}

/// Filters [index] by [query] and [category].
///
/// [category] null means "All". The Parts segment is handled by the caller: there
/// are no entries in it, and an empty result for a category that has no data
/// source must be explained, not silently rendered as "no results" — those are
/// different statements.
SearchResults runSearch(
  List<SearchEntry> index, {
  required String query,
  SearchCategory? category,
}) {
  bool inCategory(SearchCategory c) => category == null || category == c;

  final List<SearchEntry> matched = index
      .where((SearchEntry e) => inCategory(e.category) && e.matches(query))
      .toList();

  return SearchResults(
    tools: matched
        .where((SearchEntry e) => e.category == SearchCategory.tools)
        .toList(),
    parts: matched
        .where((SearchEntry e) => e.category == SearchCategory.parts)
        .toList(),
    projects: matched
        .where((SearchEntry e) => e.category == SearchCategory.projects)
        .toList(),
    destinations: matched
        .where((SearchEntry e) => e.category == SearchCategory.destinations)
        .toList(),
  );
}
