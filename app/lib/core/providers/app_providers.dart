/// Top-level dependency wiring.
///
/// Everything is a provider so tests can override any layer. Providers are
/// declared here, close to the composition root, rather than scattered through
/// feature folders — there is only one object graph in an app this size and a
/// single readable place for it is easier to reason about than many.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/android_backup_file_gateway.dart';
import '../../data/repositories/backup_file_gateway.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/customer_repository.dart';
import '../../data/repositories/quotation_repository.dart';
import '../../data/repositories/fabrication_repository.dart';
import '../../data/repositories/project_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../features/attachments/attachment_service.dart';
import '../../features/home/domain/project.dart';
import '../../features/identify/application/identify_controller.dart';
import '../../features/identify/domain/ocr_reader.dart';
import '../../features/machine_doctor/data/machine_doctor_repository.dart';
import '../../features/machine_doctor/domain/maintenance_notifier.dart';
import '../../features/machine_doctor/infrastructure/flutter_maintenance_notifier.dart';
import '../../features/machine_doctor/infrastructure/maintenance_schedule_service.dart';
import '../../features/cutting/application/plan_service.dart';
import '../../features/cutting/application/stock_service.dart';
import '../../features/projects/application/project_actions.dart';
import '../../features/search/domain/search_index.dart';
import '../../features/settings/domain/unit_system.dart';
import '../../features/workshop/domain/workshop_profile.dart';

/// The database handle. `keepAlive` because opening a SQLite connection is
/// expensive and there is exactly one per isolate.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (Ref ref) {
    final AppDatabase db = AppDatabase();
    ref.onDispose(db.close);
    return db;
  },
  name: 'appDatabase',
);

/// Phase 04 saved fabrication designs.
final Provider<FabricationRepository> fabricationRepositoryProvider =
    Provider<FabricationRepository>(
  (Ref ref) => DriftFabricationRepository(ref.watch(appDatabaseProvider)),
  name: 'fabricationRepository',
);

/// Phase 05 — stock inventory and cut-plan persistence. The stock
/// service is the ONLY writer of stock rows; optimization never
/// reaches it.
final Provider<StockService> stockServiceProvider = Provider<StockService>(
  (Ref ref) => StockService(ref.watch(appDatabaseProvider)),
  name: 'stockService',
);

final Provider<PlanService> planServiceProvider = Provider<PlanService>(
  (Ref ref) => PlanService(
    ref.watch(appDatabaseProvider),
    ref.watch(stockServiceProvider),
  ),
  name: 'planService',
);

final Provider<ProjectRepository> projectRepositoryProvider =
    Provider<ProjectRepository>(
  (Ref ref) => DriftProjectRepository(ref.watch(appDatabaseProvider)),
  name: 'projectRepository',
);

/// How many projects the Recent Projects strip shows before "View All".
const int kRecentProjectLimit = 5;

/// Live list for Recent Projects.
final StreamProvider<List<Project>> recentProjectsProvider =
    StreamProvider<List<Project>>(
  (Ref ref) => ref
      .watch(projectRepositoryProvider)
      .watchRecent(limit: kRecentProjectLimit),
  name: 'recentProjects',
);

/// Live count of live projects, used to decide empty vs populated.
final StreamProvider<int> projectCountProvider = StreamProvider<int>(
  (Ref ref) => ref.watch(projectRepositoryProvider).watchCount(),
  name: 'projectCount',
);


/// The single write path, for every screen.
final Provider<ProjectActions> projectActionsProvider =
    Provider<ProjectActions>(
  (Ref ref) => ProjectActions(ref.watch(projectRepositoryProvider)),
  name: 'projectActions',
);

// ── Batch 3: Projects dashboard view state ───────────────────────────────────
//
// Search, filter and sort live in providers rather than in the widget so that
// returning to the dashboard from a details screen preserves what the user had
// selected, and so tests can drive the state directly.

/// Current search text. Trimmed by the query, not here, so the field keeps what
/// the user typed including trailing spaces while they are still typing.
final StateProvider<String> projectSearchProvider =
    StateProvider<String>((Ref ref) => '', name: 'projectSearch');

/// Current date band.
final StateProvider<ProjectFilter> projectFilterProvider =
    StateProvider<ProjectFilter>(
  (Ref ref) => ProjectFilter.all,
  name: 'projectFilter',
);

/// Current sort order. Defaults to last modified, which is what Recent Projects
/// has always shown.
final StateProvider<ProjectSort> projectSortProvider =
    StateProvider<ProjectSort>(
  (Ref ref) => ProjectSort.modifiedDesc,
  name: 'projectSort',
);

/// The dashboard list, derived from the three view-state providers.
///
/// `autoDispose` so the query closes when the dashboard is left: an open Drift
/// stream keeps a query subscription alive, and a dashboard left in the back
/// stack should not keep re-running a LIKE scan after every unrelated write.
/// `keepAlive` would be the wrong choice here; the details screen subscribes to
/// its own single-row watch instead.
final AutoDisposeStreamProvider<List<Project>> projectListProvider =
    StreamProvider.autoDispose<List<Project>>(
  (Ref ref) {
    final ProjectFilter filter = ref.watch(projectFilterProvider);
    final ProjectSort sort = ref.watch(projectSortProvider);
    final String search = ref.watch(projectSearchProvider);
    return ref.watch(projectRepositoryProvider).watchList(
          filter: filter,
          sort: sort,
          search: search,
        );
  },
  name: 'projectList',
);

/// Every live project, for global search.
///
/// **Not** [projectListProvider]: that one is the dashboard's view, and it is
/// filtered by whatever the user last typed or selected there. Global search must
/// see every saved project regardless of the dashboard's filter state, and it is
/// autoDispose for the same reason — an open stream should close when the search
/// screen is left.
///
/// No new query: this is `watchList` with the default filter and sort, which is
/// the existing `deletedAt IS NULL` query. Search filters the names in Dart over
/// a list already bounded by the user's own record count, so there is no LIKE
/// scan per keystroke and no FTS table to migrate.
// ── Batch 5: backup and restore ─────────────────────────────────────────────
//
// One repository, one gateway. The gateway is the only thing that touches the
// document picker or the app's recovery directory; tests override it with a fake
// and exercise the whole restore flow without a device.

/// The file-access boundary. Overridden in tests; on device this is the Android
/// implementation (SAF picker for user files, app-private storage for the
/// recovery snapshot).
final Provider<BackupFileGateway> backupFileGatewayProvider =
    Provider<BackupFileGateway>(
  (Ref ref) => AndroidBackupFileGateway(),
  name: 'backupFileGateway',
);

/// Backups, restores and the pre-restore recovery snapshot.
///
/// Not autoDispose: the recovery-snapshot availability is read by Data & Storage
/// and should not re-run its file read every time the screen is rebuilt.
final Provider<BackupRepository> backupRepositoryProvider =
    Provider<BackupRepository>(
  (Ref ref) => BackupRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(backupFileGatewayProvider),
  ),
  name: 'backupRepository',
);

/// The recovery snapshot's availability, read once per visit to Data & Storage
/// and refreshed explicitly after a restore or a recovery.
final FutureProvider<RecoverySnapshotStatus> recoverySnapshotStatusProvider =
    FutureProvider<RecoverySnapshotStatus>(
  (Ref ref) => ref.watch(backupRepositoryProvider).recoveryStatus(),
  name: 'recoverySnapshotStatus',
);

final AutoDisposeStreamProvider<List<Project>> allProjectsForSearchProvider =
    StreamProvider.autoDispose<List<Project>>(
  (Ref ref) => ref.watch(projectRepositoryProvider).watchList(),
  name: 'allProjectsForSearch',
);

/// One project by id, for the details screen.
final AutoDisposeStreamProviderFamily<Project?, String> projectByIdProvider =
    StreamProvider.autoDispose.family<Project?, String>(
  (Ref ref, String id) =>
      ref.watch(projectRepositoryProvider).watchById(id),
  name: 'projectById',
);

/// Whether the dashboard's search row is revealed.
///
/// Kept separate from the query itself so closing search can keep the text (a
/// user who closes the field to see more results should not lose what they
/// typed) - clearing is an explicit action on the field or the no-matches state.
final StateProvider<bool> projectSearchOpenProvider =
    StateProvider<bool>((Ref ref) => false, name: 'projectSearchOpen');

// ── Batch 4: settings and onboarding ────────────────────────────────────────
//
// One repository, watched by two screens. Onboarding's Units step and the
// Settings "Units" destination read and write the same row, so they cannot
// disagree — there is no second copy of the preference anywhere in the app.

/// The persistence boundary for preferences.
final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>(
  (Ref ref) => DriftSettingsRepository(ref.watch(appDatabaseProvider)),
  name: 'settingsRepository',
);

/// Live stored preferences.
///
/// `keepAlive` (the default) on purpose: the router's first-launch redirect reads
/// this, and a value that disposed between reads would make the app flicker
/// between "show onboarding" and "show Home" on a cold start.
final StreamProvider<AppSettingsSnapshot> appSettingsProvider =
    StreamProvider<AppSettingsSnapshot>(
  (Ref ref) => ref.watch(settingsRepositoryProvider).watch(),
  name: 'appSettings',
);

/// The selected measurement system, with the documented default while the first
/// read is still in flight.
///
/// Deliberately not `AsyncValue`: every consumer wants a value to draw, and the
/// default is a real answer, not a placeholder. Errors fall back to the same
/// default rather than blocking the UI — a preference that cannot be read must not
/// stop a workshop from opening its projects.
final Provider<UnitSystem> unitSystemProvider = Provider<UnitSystem>(
  (Ref ref) =>
      ref.watch(appSettingsProvider).valueOrNull?.unitSystem ??
      UnitSystem.fallback,
  name: 'unitSystem',
);

/// Whether onboarding has been completed or skipped.
///
/// Returns null while unknown, which the router treats as "wait" rather than
/// guessing — guessing false would show onboarding to a returning user on every
/// cold start for one frame.
final Provider<bool?> onboardingCompletedProvider = Provider<bool?>(
  (Ref ref) => ref.watch(appSettingsProvider).valueOrNull?.onboardingCompleted,
  name: 'onboardingCompleted',
);

// ── Phase 02: catalogue, identification, saved references ───────────────────
//
// One repository per concern, matching the composition-root rule above: the
// object graph stays readable in one file, and every layer stays overridable
// in tests.

/// The bundled-catalogue import/read boundary.
final Provider<CatalogRepository> catalogRepositoryProvider =
    Provider<CatalogRepository>(
  (Ref ref) => CatalogRepository(ref.watch(appDatabaseProvider)),
  name: 'catalogRepository',
);

/// Seeds the catalogue on first read and exposes the outcome.
///
/// `FutureProvider` (not a blocking gate): screens that need catalogue data
/// watch this and render a real loading / error / ready state, so a broken
/// asset is an honest error message, never a hang and never fake candidates.
/// `ensureImported` is idempotent, so many watchers cost one parse.
final FutureProvider<CatalogImportOutcome> catalogueSeedProvider =
    FutureProvider<CatalogImportOutcome>(
  (Ref ref) => ref.watch(catalogRepositoryProvider).ensureImported(),
  name: 'catalogueSeed',
);

/// The identify flow's cross-screen state: the last search result (so the
/// matches screen can open pushed and the finder's inputs — held in the
/// finder widgets on the navigation stack — survive a round trip) and the
/// compare selection.
final NotifierProvider<IdentifyController, IdentifyState>
    identifyControllerProvider =
        NotifierProvider<IdentifyController, IdentifyState>(
  IdentifyController.new,
  name: 'identifyController',
);

/// On-device text recognition port. The default implementation is the honest
/// unavailable adapter (blocker B-OCR-1): no recognition is claimed, and the
/// manual confirmation flow is the working path. A future reviewed reader
/// overrides this provider — nothing else changes.
final Provider<OcrReader> ocrReaderProvider = Provider<OcrReader>(
  (Ref ref) => const UnavailableOcrReader(),
  name: 'ocrReader',
);

/// Phase 07 overrides [ocrReaderProvider] in `main()` with the reviewed
/// ML Kit adapter; the default above stays the honest fallback and the
/// unit-test default (see ocr_reader.dart).

/// Phase 07 Machine Doctor data access.
final StreamProvider<List<MachineRow>> machineListProvider =
    StreamProvider<List<MachineRow>>(
  (Ref ref) =>
      ref.watch(machineDoctorRepositoryProvider).watchMachines(),
  name: 'machineList',
);

final Provider<MachineDoctorRepository> machineDoctorRepositoryProvider =
    Provider<MachineDoctorRepository>(
  (Ref ref) => DriftMachineDoctorRepository(ref.watch(appDatabaseProvider)),
  name: 'machineDoctorRepository',
);

/// Maintenance-reminder delivery (local notifications, inexact 09:00).
final Provider<MaintenanceNotifierPort> maintenanceNotifierProvider =
    Provider<MaintenanceNotifierPort>(
  (Ref ref) => FlutterMaintenanceNotifier(),
  name: 'maintenanceNotifier',
);

/// Reconciles maintenance-schedule rows with [maintenanceNotifierProvider].
final Provider<MaintenanceScheduleService> maintenanceScheduleServiceProvider =
    Provider<MaintenanceScheduleService>(
  (Ref ref) => MaintenanceScheduleService(
    db: ref.watch(appDatabaseProvider),
    notifier: ref.watch(maintenanceNotifierProvider),
  ),
  name: 'maintenanceScheduleService',
);

/// Global Search → Parts: genuine catalogue results as search entries.
///
/// Query runs against the imported bundle (designation, description, family
/// words — SQL LIKE, bounded at 30 rows). Empty query or a failed seed
/// yields an empty list; the search screen renders its own honest states.
final FutureProviderFamily<List<SearchEntry>, String> partsSearchProvider =
    FutureProvider.family<List<SearchEntry>, String>(
  (Ref ref, String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const <SearchEntry>[];
    await ref.watch(catalogueSeedProvider.future);
    final List<PartSpecRow> rows =
        await ref.watch(catalogRepositoryProvider).search(trimmed);
    return <SearchEntry>[
      for (final PartSpecRow row in rows)
        SearchEntry(
          category: SearchCategory.parts,
          title: row.designation,
          subtitle: '${row.description} · ${row.family}',
          keywords: <String>[
            row.designationKey.toLowerCase(),
            row.description.toLowerCase(),
            row.family,
            row.subtype,
          ],
          route: '/identify/part/${row.id}',
          routeName: 'identifyPart',
          pathParameters: <String, String>{'id': row.id},
        ),
    ];
  },
  name: 'partsSearch',
);

/// Library / saved-references view state.
final StateProvider<String> savedPartsSearchProvider =
    StateProvider<String>((Ref ref) => '', name: 'savedPartsSearch');

final StateProvider<String?> savedPartsFamilyProvider =
    StateProvider<String?>((Ref ref) => null, name: 'savedPartsFamily');

/// Live saved references matching the Library filters.
final StreamProvider<List<SavedPartRow>> savedPartsListProvider =
    StreamProvider<List<SavedPartRow>>(
  (Ref ref) => ref.watch(appDatabaseProvider).watchSavedParts(
        family: ref.watch(savedPartsFamilyProvider),
        search: ref.watch(savedPartsSearchProvider),
      ),
  name: 'savedPartsList',
);

/// Whether one catalogue record is already saved (detail screen's honest
/// saved state and duplicate guard).
final AutoDisposeFutureProviderFamily<bool, String> isPartSavedProvider =
    FutureProvider.autoDispose.family<bool, String>(
  (Ref ref, String partId) =>
      ref.watch(appDatabaseProvider).isPartSaved(partId),
  name: 'isPartSaved',
);

/// The saved reference for one catalogue record (detail screen's saved
/// state, note editing and associations).
final AutoDisposeFutureProviderFamily<SavedPartRow?, String>
    savedByPartIdProvider =
        FutureProvider.autoDispose.family<SavedPartRow?, String>(
  (Ref ref, String partId) =>
      ref.watch(appDatabaseProvider).getSavedPartByPartId(partId),
  name: 'savedByPartId',
);

/// One saved reference by id (Library list → snapshot detail fallback).
final AutoDisposeFutureProviderFamily<SavedPartRow?, String>
    savedPartByIdProvider = FutureProvider.autoDispose.family<SavedPartRow?, String>(
  (Ref ref, String id) => ref.watch(appDatabaseProvider).getSavedPart(id),
  name: 'savedPartById',
);

/// Saved references attached to one project (project workspace Parts list).
final AutoDisposeStreamProviderFamily<List<SavedPartRow>, String>
    savedPartsForProjectProvider =
        StreamProvider.autoDispose.family<List<SavedPartRow>, String>(
  (Ref ref, String projectId) =>
      ref.watch(appDatabaseProvider).watchSavedPartsForProject(projectId),
  name: 'savedPartsForProject',
);

/// Projects a saved reference is attached to (detail screen's associations).
final AutoDisposeStreamProviderFamily<List<ProjectRow>, String>
    projectsForSavedPartProvider =
        StreamProvider.autoDispose.family<List<ProjectRow>, String>(
  (Ref ref, String savedPartId) =>
      ref.watch(appDatabaseProvider).watchProjectsForSavedPart(savedPartId),
  name: 'projectsForSavedPart',
);

// ── Phase 03: calculators, presets, custom formulas, material links ────────
//
// Streams over the Phase 03 tables. The screens watch these and write
// through the DAO on `appDatabaseProvider` — there is no second repository
// layer for four tables whose every access is a single query.

/// Calculation history for one calculator, newest first. The family key is
/// the registry id (`c01-gear-ratio`); rows may dangle if a calculator is
/// retired and then show an honest "no longer available".
final AutoDisposeStreamProviderFamily<List<CalculationHistoryRow>, String>
    calculationHistoryProvider =
        StreamProvider.autoDispose.family<List<CalculationHistoryRow>, String>(
  (Ref ref, String calculatorId) => ref
      .watch(appDatabaseProvider)
      .watchCalculationHistory(calculatorId: calculatorId),
  name: 'calculationHistory',
);

/// Saved presets (reusable input sets) for one calculator.
final AutoDisposeStreamProviderFamily<List<CalcPresetRow>, String>
    presetsProvider =
        StreamProvider.autoDispose.family<List<CalcPresetRow>, String>(
  (Ref ref, String calculatorId) =>
      ref.watch(appDatabaseProvider).watchPresetsForCalculator(calculatorId),
  name: 'presets',
);

/// The user's custom formula library. Expressions are parsed by the
/// sandboxed arithmetic evaluator in `custom_formula.dart` — validated and
/// evaluated, never executed as code.
final AutoDisposeStreamProvider<List<CustomFormulaRow>> customFormulasProvider =
    StreamProvider.autoDispose<List<CustomFormulaRow>>(
  (Ref ref) => ref.watch(appDatabaseProvider).watchCustomFormulas(),
  name: 'customFormulas',
);

/// Links attaching one shipped material record to stock (a saved reference)
/// or a project. Shipped records are code, not rows — hence materialId.
final AutoDisposeStreamProviderFamily<List<MaterialLinkRow>, String>
    materialLinksProvider =
        StreamProvider.autoDispose.family<List<MaterialLinkRow>, String>(
  (Ref ref, String materialId) =>
      ref.watch(appDatabaseProvider).watchLinksForMaterial(materialId),
  name: 'materialLinks',
);

// ── Phase 06: customers, quotations, attachments, workshop profile ──────────

/// Local customer records (no cloud, no contact scraping).
final Provider<CustomerRepository> customerRepositoryProvider =
    Provider<CustomerRepository>(
  (Ref ref) => DriftCustomerRepository(ref.watch(appDatabaseProvider)),
  name: 'customerRepository',
);

/// Quotations + invoice/receipt records. Built on the settings repository so
/// document numbering stays in one place.
final Provider<QuotationRepository> quotationRepositoryProvider =
    Provider<QuotationRepository>(
  (Ref ref) => DriftQuotationRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(settingsRepositoryProvider),
  ),
  name: 'quotationRepository',
);

/// App-private project attachments.
final Provider<AttachmentService> attachmentServiceProvider =
    Provider<AttachmentService>(
  (Ref ref) =>
      AttachmentService(ref.watch(appDatabaseProvider)),
  name: 'attachmentService',
);

/// The workshop profile, live (name, contact, terms, numbering prefixes).
/// Emits an all-defaults profile until the user fills it in — reads never
/// write.
/// Every stock row, for global search and management lists. One system —
/// the Phase 05 stock items are the inventory.
final AutoDisposeStreamProvider<List<StockItemRow>> stockListProvider =
    AutoDisposeStreamProvider<List<StockItemRow>>(
  (Ref ref) => ref.watch(stockServiceProvider).watchStock(),
);

final StreamProvider<WorkshopProfile> workshopProfileProvider =
    StreamProvider<WorkshopProfile>(
  (Ref ref) =>
      ref.watch(settingsRepositoryProvider).watchWorkshopProfile(),
  name: 'workshopProfile',
);

/// Customer search text for the m57 list.
final StateProvider<String> customerSearchProvider =
    StateProvider<String>((Ref ref) => '', name: 'customerSearch');

/// Include archived customers in the m57 list.
final StateProvider<bool> customerIncludeArchivedProvider =
    StateProvider<bool>((Ref ref) => false, name: 'customerIncludeArchived');

/// Live customer list for m57 and every customer picker.
final AutoDisposeStreamProvider<List<CustomerRow>> customerListProvider =
    StreamProvider.autoDispose<List<CustomerRow>>(
  (Ref ref) => ref.watch(customerRepositoryProvider).watchList(
        search: ref.watch(customerSearchProvider),
        includeArchived: ref.watch(customerIncludeArchivedProvider),
      ),
  name: 'customerList',
);

/// Quotation list scope: null = every quotation (Settings → Quotations);
/// set to a project id by the workspace Quote row.
final StateProvider<String?> quotationProjectFilterProvider =
    StateProvider<String?>((Ref ref) => null, name: 'quotationProjectFilter');

/// Quotations for the current scope, newest first.
final AutoDisposeStreamProvider<List<QuotationRow>> quotationListProvider =
    StreamProvider.autoDispose<List<QuotationRow>>(
  (Ref ref) => ref.watch(quotationRepositoryProvider).watchList(
        projectId: ref.watch(quotationProjectFilterProvider),
      ),
  name: 'quotationList',
);

/// Invoice/receipt records for the current scope.
final StateProvider<String?> invoiceProjectFilterProvider =
    StateProvider<String?>((Ref ref) => null, name: 'invoiceProjectFilter');

/// Lines of one quotation — the preview and the line editor both read this
/// so the two screens can never disagree about what is in the document.
final AutoDisposeStreamProviderFamily<List<QuoteLineRow>, String>
    quotationLinesProvider =
    AutoDisposeStreamProviderFamily<List<QuoteLineRow>, String>(
  (Ref ref, String quoteId) =>
      ref.watch(quotationRepositoryProvider).watchLines(quoteId),
);

final AutoDisposeStreamProvider<List<InvoiceRow>> invoiceListProvider =
    StreamProvider.autoDispose<List<InvoiceRow>>(
  (Ref ref) => ref.watch(quotationRepositoryProvider).watchInvoices(
        projectId: ref.watch(invoiceProjectFilterProvider),
      ),
  name: 'invoiceList',
);
