/// Phase 03 contribution to the global search index.
///
/// The static half of the index stays const and reviewable in
/// `search_index.dart`; the registries here are code — specs carry
/// functions, so they cannot be const. This file is the only place that
/// turns registry records into search entries, so what global search can
/// find is exactly what the Tools screens can open, by the same paths.
library;

import '../../search/domain/search_index.dart';
import 'calculators/calculator_spec.dart';
import 'calculators/registry.dart';
import 'materials/material_library.dart';

/// Every Phase 03 searchable destination: the fourteen calculators, the
/// custom formula library, and the seven shipped material records.
///
/// All are `SearchCategory.tools` — they are tool content inside the Tools
/// modules, not app destinations. No `routeName`: each entry navigates by
/// path, which is also what a bookmark to the same URL does.
List<SearchEntry> phase03SearchEntries() {
  return <SearchEntry>[
    for (final CalculatorSpec spec in kCalculatorRegistry)
      SearchEntry(
        category: SearchCategory.tools,
        title: spec.title,
        subtitle: spec.description,
        keywords: <String>[
          'calculator',
          spec.category,
          ...spec.id.split('-'),
        ],
        route: '/tools/calculators/${spec.id}',
      ),
    const SearchEntry(
      category: SearchCategory.tools,
      title: 'Custom formulas',
      subtitle: 'Your own sandboxed formulas',
      keywords: <String>['formula', 'formulas', 'expression', 'custom'],
      route: '/tools/formulas',
    ),
    for (final MaterialRecord record in kMaterialLibrary)
      SearchEntry(
        category: SearchCategory.tools,
        title: record.designation,
        subtitle: '${record.commonName} · ${record.condition}',
        keywords: <String>[
          'material',
          record.commonName,
          record.family,
          ...record.id.split('-'),
        ],
        route: '/tools/materials-library/${record.id}',
      ),
  ];
}
