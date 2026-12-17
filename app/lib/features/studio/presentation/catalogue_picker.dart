/// Verified catalogue choices for the m72 sheet (Phase 09 §14).
///
/// Reads Phase 08's catalogue through the app's own repository — the
/// same rows the catalogue screens show — so a studio component can
/// adopt a real, source-verified designation and its dimensions. No
/// manufacturer specification is ever invented here: only imported
/// records appear.
library;

import '../../../data/database/app_database.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../catalog/domain/catalog_record.dart';
import '../domain/studio_types.dart';

class StudioCatalogueChoice {
  const StudioCatalogueChoice({
    required this.id,
    required this.label,
    required this.dims,
  });

  final String id;
  final String label;

  /// Dimensions adopted by the component (only keys the kind
  /// understands are applied by the controller).
  final Map<StudioDimension, double> dims;
}

/// Bearing records: adoption copies bore/OD/width (real geometry).
/// [db] is the app database (from `appDatabaseProvider`).
Future<List<StudioCatalogueChoice>> studioBearingChoices(
    AppDatabase db) async {
  final CatalogRepository repo = CatalogRepository(db);
  final List<CatalogRecord> records =
      await repo.familyRecords('bearing', limit: 300);
  return <StudioCatalogueChoice>[
    for (final CatalogRecord r in records)
      if (r.verificationStatus != VerificationStatus.fixture)
      StudioCatalogueChoice(
        id: r.id,
        label: _label(r),
        dims: <StudioDimension, double>{
          if (r.dimensions.boreM != null)
            StudioDimension.bore: r.dimensions.boreM!,
          if (r.dimensions.outerM != null)
            StudioDimension.outer: r.dimensions.outerM!,
          if (r.dimensions.widthM != null)
            StudioDimension.width: r.dimensions.widthM!,
        },
      ),
  ];
}

/// Belt records: designation only — belt geometry stays the entered
/// pitch/diameter (the catalogue carries no V-belt section data this
/// app can honestly adopt).
Future<List<StudioCatalogueChoice>> studioBeltChoices(AppDatabase db) async {
  final CatalogRepository repo = CatalogRepository(db);
  final List<CatalogRecord> records =
      await repo.familyRecords('belt', limit: 300);
  return <StudioCatalogueChoice>[
    for (final CatalogRecord r in records)
      if (r.verificationStatus != VerificationStatus.fixture)
      StudioCatalogueChoice(id: r.id, label: _label(r), dims: const {}),
  ];
}

String _label(CatalogRecord r) {
  final String dims = <String>[
    if (r.dimensions.boreM != null)
      'bore ${(r.dimensions.boreM! * 1000).toStringAsFixed(1)}',
    if (r.dimensions.outerM != null)
      'OD ${(r.dimensions.outerM! * 1000).toStringAsFixed(1)}',
    if (r.dimensions.widthM != null)
      'W ${(r.dimensions.widthM! * 1000).toStringAsFixed(1)}',
    if (r.dimensions.lengthM != null)
      'L ${(r.dimensions.lengthM! * 1000).toStringAsFixed(0)}',
  ].join(' · ');
  return dims.isEmpty ? r.designation : '${r.designation} · $dims';
}
