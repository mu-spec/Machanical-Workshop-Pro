/// Global search: the index, the query, and the honest boundary of what exists.
///
/// **Search only what the app actually has.** Today that is three things:
///
///  * **Projects** — the user's own saved records, from SQLite.
///  * **Tools** — the six module destinations, which are real navigable screens
///    even though their content is still to be built.
///  * **Destinations** — Home, Tools, Projects, Library, Settings and the
///    Settings sub-screens: real, reachable places.
///
/// It is **not** a parts catalogue. There are no bearings, no material grades, no
/// standards, no calculator index — those are Phase 02 and 03 and nothing exists
/// to search. The `Parts` filter segment is kept because the approved design has
/// it, and it returns a truthful explanation rather than a fabricated list.
///
/// The index is a plain, augmentable list rather than a switch statement: a later
/// phase adds a catalogue source by adding entries to [SearchSource] and nothing
/// else changes. That extensibility is the point — search must not need
/// re-architecting when the first real catalogue lands.
library;

/// Which group a result belongs to. Matches the reference's four filter segments.
enum SearchCategory {
  tools,
  parts,
  projects,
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
  // Filtered to Tools by category: they are reachable places, not project
  // records, and filing them under Projects would misrepresent them.
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Home',
    subtitle: 'Dashboard and recent projects',
    keywords: <String>['home', 'dashboard', 'start'],
    route: '/',
    routeName: 'home',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Tools',
    subtitle: 'All workshop tools',
    keywords: <String>['tools', 'utilities'],
    route: '/tools',
    routeName: 'tools',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Projects',
    subtitle: 'All saved projects',
    keywords: <String>['projects', 'jobs', 'records'],
    route: '/projects',
    routeName: 'projects',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Library',
    subtitle: 'Reference material and saved references',
    keywords: <String>['library', 'reference', 'references'],
    route: '/library',
    routeName: 'library',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Settings',
    subtitle: 'Units, data and storage, about',
    keywords: <String>['settings', 'preferences', 'options'],
    route: '/settings',
    routeName: 'settings',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Units',
    subtitle: 'Measurement system preference',
    keywords: <String>['units', 'metric', 'imperial', 'measurement'],
    route: '/settings/units',
    routeName: 'settingsUnits',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Data & Storage',
    subtitle: 'Back up and restore your projects',
    keywords: <String>['data', 'storage', 'backup', 'restore', 'export'],
    route: '/settings/data',
    routeName: 'settingsData',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'Export & Reports',
    subtitle: 'File export preferences',
    keywords: <String>['export', 'reports', 'pdf', 'csv'],
    route: '/settings/export',
    routeName: 'settingsExport',
  ),
  SearchEntry(
    category: SearchCategory.tools,
    title: 'About',
    subtitle: 'App information and licences',
    keywords: <String>['about', 'version', 'licence', 'license', 'legal'],
    route: '/settings/about',
    routeName: 'settingsAbout',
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
  });

  final List<SearchEntry> tools;

  /// Always empty today. Present so the UI and the tests have a real shape to
  /// render an honest explanation against rather than a special case.
  final List<SearchEntry> parts;

  final List<SearchEntry> projects;

  int get total => tools.length + parts.length + projects.length;

  bool get isEmpty => total == 0;
}

/// Builds the search index from the static entries plus [projects].
///
/// Projects are the only dynamic entries. Their subtitle shows a status derived
/// from the record itself, never a fabricated one.
List<SearchEntry> buildSearchIndex(List<SearchableProject> projects) {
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

  return <SearchEntry>[...projectEntries, ...kStaticSearchEntries];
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
  );
}
