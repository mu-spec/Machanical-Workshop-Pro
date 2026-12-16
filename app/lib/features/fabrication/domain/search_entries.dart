/// Phase 04 search entries — one per family plus the studio itself, all in
/// `SearchCategory.tools`, contributed through the same `extraEntries`
/// channel as the Phase 03 registry.
library;

import '../../search/domain/search_index.dart';
import 'families/family_spec.dart';

List<SearchEntry> phase04SearchEntries() {
  return <SearchEntry>[
    const SearchEntry(
      category: SearchCategory.tools,
      title: 'Fabrication Studio',
      subtitle: 'Pattern developments, BOM and exports',
      keywords: <String>['fabrication', 'studio', 'pattern', 'develop',
        'cutting', 'dxf', 'pdf'],
      route: '/tools/fabrication-studio',
    ),
    for (final FamilySpec spec in kFamilySpecs)
      SearchEntry(
        category: SearchCategory.tools,
        title: '${spec.title} pattern',
        subtitle: spec.blurb,
        keywords: <String>[
          'fabrication',
          'pattern',
          spec.familyId,
          ...spec.fields.map((FamilyFieldSpec f) => f.id.toLowerCase()),
        ],
        route: '/tools/fabrication-studio/f/${spec.familyId}',
      ),
  ];
}
