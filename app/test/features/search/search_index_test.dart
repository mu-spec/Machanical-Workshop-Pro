/// Search domain: the index, the query, and the honest boundary of what exists.
///
/// Pure tests. The point being defended is that search can only ever return
/// things the app genuinely has: saved projects, the six tool modules, and
/// reachable destinations. It must never produce a part, a material grade or a
/// calculation, because none exist.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/search/domain/search_index.dart';

SearchableProject _project(String id, String name) => SearchableProject(
      id: id,
      name: name,
      updatedAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  final List<SearchEntry> index = buildSearchIndex(<SearchableProject>[
    _project('id-1', 'Reducer plate'),
    _project('id-2', 'Bracket jig'),
    _project('id-3', 'Reducer housing'),
  ]);

  group('index contents', () {
    test('contains the six tool modules', () {
      final List<SearchEntry> tools = runSearch(index, query: '')
          .tools;
      final Set<String> names = tools.map((SearchEntry e) => e.title).toSet();
      expect(
        names,
        <String>{
          'Calculators',
          'Part Identifier',
          'Fabrication Studio',
          'Cutting Optimizer',
          'Materials Library',
          '3D Viewer',
        },
      );
    });

    test('contains no parts, because no catalogue exists', () {
      expect(runSearch(index, query: '').parts, isEmpty);
      expect(
        index.where((SearchEntry e) => e.category == SearchCategory.parts),
        isEmpty,
      );
    });

    test('destinations are not filed as tools', () {
      final List<SearchEntry> tools = runSearch(index, query: '').tools;
      expect(tools.map((SearchEntry e) => e.title), isNot(contains('Settings')));
      final List<SearchEntry> destinations =
          runSearch(index, query: '').destinations;
      expect(
        destinations.map((SearchEntry e) => e.title),
        containsAll(<String>['Home', 'Library', 'Settings', 'Data & Storage']),
      );
    });

    test('every entry has a route that is not a fabricated path', () {
      for (final SearchEntry e in index) {
        expect(e.route, startsWith('/'));
        expect(e.title.trim(), isNotEmpty);
        expect(e.subtitle.trim(), isNotEmpty);
      }
    });

    test('project entries carry their id as a path parameter', () {
      final SearchEntry entry = runSearch(
        index,
        query: 'Reducer plate',
        category: SearchCategory.projects,
      ).projects.single;
      expect(entry.routeName, 'projectDetail');
      expect(entry.pathParameters, <String, String>{'id': 'id-1'});
    });
  });

  group('query matching', () {
    test('is case-insensitive over project names', () {
      expect(
        runSearch(index, query: 'REDUCER').projects.map((SearchEntry e) => e.title),
        <String>['Reducer plate', 'Reducer housing'],
      );
      expect(
        runSearch(index, query: 'reducer').projects,
        hasLength(2),
      );
    });

    test('matches a partial word', () {
      expect(
        runSearch(index, query: 'brack').projects.single.title,
        'Bracket jig',
      );
    });

    test('matches tool titles and keywords', () {
      expect(
        runSearch(index, query: 'calcu').tools.map((SearchEntry e) => e.title),
        contains('Calculators'),
      );
      // A keyword the title does not contain still finds the destination.
      expect(
        runSearch(index, query: 'backup').destinations.map((SearchEntry e) => e.title),
        contains('Data & Storage'),
      );
    });

    test('a query with no match returns empty, not a fallback list', () {
      final SearchResults results = runSearch(index, query: 'zzzznotathing');
      expect(results.isEmpty, isTrue);
      expect(results.total, 0);
    });

    test('an empty query returns everything, for the grouped overview', () {
      final SearchResults results = runSearch(index, query: '   ');
      expect(results.projects, hasLength(3));
      expect(results.tools, hasLength(6));
      expect(results.isEmpty, isFalse);
    });

    test('trimming: leading and trailing spaces do not change the match', () {
      expect(
        runSearch(index, query: '  reducer  ').projects,
        hasLength(2),
      );
    });
  });

  group('category filters', () {
    test('the Projects filter returns projects only', () {
      final SearchResults results =
          runSearch(index, query: 'reducer', category: SearchCategory.projects);
      expect(results.projects, hasLength(2));
      expect(results.tools, isEmpty);
      expect(results.destinations, isEmpty);
    });

    test('the Tools filter returns tools only, never destinations', () {
      final SearchResults results =
          runSearch(index, query: '', category: SearchCategory.tools);
      expect(results.tools, hasLength(6));
      expect(results.destinations, isEmpty);
      expect(results.projects, isEmpty);
    });

    test('the Parts filter is empty even for a broad query', () {
      final SearchResults results =
          runSearch(index, query: '', category: SearchCategory.parts);
      expect(results.isEmpty, isTrue);
    });

    test('no filter means everything', () {
      final SearchResults results = runSearch(index, query: '');
      expect(results.total, 3 + 6 + 9);
    });
  });

  group('extensibility', () {
    test('a new catalogue source only needs new entries', () {
      // A stand-in for a Phase 02 catalogue: a parts entry added to the list.
      const SearchEntry bearing = SearchEntry(
        category: SearchCategory.parts,
        title: '6204 bearing',
        subtitle: 'Deep groove ball bearing',
        keywords: <String>['bearing', '6204'],
        route: '/library/parts/6204',
      );
      final List<SearchEntry> extended = <SearchEntry>[...index, bearing];
      final SearchResults results =
          runSearch(extended, query: '6204', category: SearchCategory.parts);
      expect(results.parts.single.title, '6204 bearing');
    });
  });
}
