/// Phase 06 project workspace: metadata persistence, unique job numbers
/// surfaced as a friendly conflict, duplicate/archive/reopen, real counts,
/// stale-source flagging, and the honest rectangular reducer flow — a
/// rectangular blank fixture solved, accepted against real stock, then
/// imported into a quotation with quantities derived from the accepted
/// plan (never re-entered geometry). Not executed in the authoring
/// workspace (analyze/test are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/data/repositories/quotation_repository.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/cutting/application/plan_service.dart';
import 'package:mwp_workshop/features/cutting/application/stock_service.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/solver2d.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';

void main() {
  late AppDatabase db;
  late DriftProjectRepository projects;
  late DriftQuotationRepository quotations;
  late StockService stock;
  late PlanService plans;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    projects = DriftProjectRepository(db);
    quotations =
        DriftQuotationRepository(db, DriftSettingsRepository(db));
    stock = StockService(db);
    plans = PlanService(db, stock);
  });

  tearDown(() => db.close());

  group('metadata persistence', () {
    test('job number, customer, status, priority, dates and notes round-trip',
        () async {
      final Project p = await projects.create('Booth frame');
      final DateTime due = DateTime.utc(2026, 4, 1);
      await projects.updateMetadata(
        p.id,
        name: 'Booth frame',
        jobNumber: 'JOB-2026-014',
        customerId: 'cust-1',
        status: 'active',
        priority: 'urgent',
        dueDate: due,
        notes: 'Galvanised, delivery to Bay 3',
      );

      final List<Project> rows =
          await projects.watchList().first;
      final Project loaded =
          rows.singleWhere((Project r) => r.id == p.id);
      expect(loaded.jobNumber, 'JOB-2026-014');
      expect(loaded.customerId, 'cust-1');
      expect(loaded.status, 'active');
      expect(loaded.priority, 'urgent');
      expect(loaded.dueDate, due);
      expect(loaded.notes, 'Galvanised, delivery to Bay 3');
    });

    test('duplicate job numbers are refused with ProjectWriteConflict',
        () async {
      final Project a = await projects.create('Frame A');
      await projects.updateMetadata(
        a.id,
        name: 'Frame A',
        jobNumber: 'JOB-DUP',
        status: 'draft',
        priority: 'normal',
      );
      final Project b = await projects.create('Frame B');

      await expectLater(
        projects.updateMetadata(
          b.id,
          name: 'Frame B',
          jobNumber: 'JOB-DUP',
          status: 'draft',
          priority: 'normal',
        ),
        throwsA(isA<ProjectWriteConflict>()),
      );

      // The second project kept its own (absent) number — nothing moved.
      final Project after = (await projects.watchList().first)
          .singleWhere((Project r) => r.id == b.id);
      expect(after.jobNumber, isNull);
    });

    test('duplicate copies metadata and associations, not identity',
        () async {
      final Project src = await projects.create('Original');
      await projects.updateMetadata(
        src.id,
        name: 'Original',
        jobNumber: 'JOB-ORIG',
        status: 'active',
        priority: 'high',
        notes: 'keep me',
      );
      final Project copy = await projects.duplicate(src);

      expect(copy.id, isNot(src.id));
      expect(copy.name, 'Original (copy)');
      expect(copy.status, 'draft', reason: 'a copy starts as a draft');
      expect(copy.jobNumber, isNull,
          reason: 'a copied number would claim identity');
      expect(copy.notes, 'keep me');
      expect(copy.isArchived, isFalse);
    });

    test('archive hides, reopen restores — history survives both', () async {
      final Project p = await projects.create('Season job');
      await projects.softDelete(p.id);

      List<Project> rows = await projects.watchList().first;
      expect(rows.any((Project r) => r.id == p.id), isFalse,
          reason: 'archived rows leave the live list');

      await projects.reopen(p.id);
      rows = await projects.watchList().first;
      final Project restored =
          rows.singleWhere((Project r) => r.id == p.id);
      expect(restored.isArchived, isFalse);
      expect(restored.deletedAt, isNull);
      expect(restored.name, 'Season job');
    });
  });

  group('stale-source flagging', () {
    test('setSourceOutdated flips drafts and is ignored on issued rows',
        () async {
      final Project p = await projects.create('Source project');
      final QuotationRow draft = await quotations.createDraft(
        projectId: p.id,
        currency: 'USD',
        title: 'From project',
      );
      await quotations.replaceLines(draft.id, <QuoteLineDraft>[
        QuoteLineDraft(
          kind: 'material',
          description: 'Sheet',
          quantityMicros: 1000000,
          unit: 'pc',
          unitPriceMinor: 1000,
          unitCostMinor: null,
          discountRatePpm: 0,
          currency: 'USD',
          sourceKind: null,
          sourceRefId: null,
          sourceRevision: null,
          sortOrder: 0,
        ),
      ]);

      await quotations.setSourceOutdated(draft.id, true);
      QuotationRow row = (await quotations.watchList().first)
          .singleWhere((QuotationRow r) => r.id == draft.id);
      expect(row.sourceOutdated, isTrue,
          reason: 'a changed source is visible, never silent');

      await quotations.setSourceOutdated(draft.id, false);
      row = (await quotations.watchList().first)
          .singleWhere((QuotationRow r) => r.id == draft.id);
      expect(row.sourceOutdated, isFalse);

      // Issued rows keep their frozen state: the flag never flips them.
      final QuotationRow issued = await quotations.issue(draft.id);
      await quotations.setSourceOutdated(issued.id, true);
      final QuotationRow afterIssue = (await quotations.watchList().first)
          .singleWhere((QuotationRow r) => r.id == issued.id);
      expect(afterIssue.status, 'issued');
      expect(afterIssue.sourceOutdated, isFalse);
      expect(afterIssue.number, isNotNull,
          reason: 'issue claimed a real document number');
      expect(afterIssue.workshopSnapshotJson, isNotNull,
          reason: 'issue froze the workshop snapshot');
    });
  });

  group('rectangular reducer flow (geometry gate respected)', () {
    test('rectangular blank → solve → accept → import into a quote',
        () async {
      // ── Fixture: a rectangular blank and rectangular parts only ──────
      const CutJobInput input = CutJobInput(
        name: 'Reducer plate blanks',
        units: 'mm',
        mode: CutMode.cut2d,
        constraints: CutConstraints(
          kerfM: 0.01,
          minOffcutM: 0.1,
        ),
        stocks: <StockSpec>[
          StockSpec(
            id: 's1',
            label: 'Plate 1000×1000',
            kind: StockKind.sheet,
            widthM: 1.0,
            heightM: 1.0,
            quantity: 3,
          ),
        ],
        pieces: <PieceSpec>[
          PieceSpec(
            id: 'p1',
            label: 'Plate 490',
            widthM: 0.49,
            heightM: 0.49,
            quantity: 2,
          ),
        ],
      );

      // ── Solve through the real engine (no geometry re-entry) ─────────
      final CutPlanResult? solved = solve2d(input, strategy: 'guillotine-bssf');
      expect(solved, isNotNull);
      final CutPlanResult plan = solved!;
      expect(plan.complete, isTrue, reason: plan.unplaced.toString());
      expect(plan.placements, hasLength(2));

      // ── Real stock to accept against ─────────────────────────────────
      final StockOpResult seeded = await stock.upsertStock(
        opId: 'seed-sheet',
        id: 's1',
        name: 'Plate 1000×1000',
        kind: 'sheet',
        quantity: 3,
      );
      expect(seeded.ok, isTrue, reason: seeded.message);

      // ── Persist and accept — the one and only path to deduction ──────
      final String planId = await plans.savePlan(
        input: input,
        plan: plan,
        strategy: 'guillotine-bssf',
        planName: 'Rectangular fixture',
      );
      final StockOpResult accepted =
          await plans.acceptPlan(planId: planId, input: input, plan: plan);
      expect(accepted.ok, isTrue, reason: accepted.message);

      // Stock moved exactly once (both placements open one instance)…
      final StockItemRow sheet =
          (await stock.watchStock().first)
              .singleWhere((StockItemRow r) => r.id == 's1');
      expect(sheet.quantity, 2, reason: 'one opened instance consumed');

      // …and reusable offcuts were created from the plan's real geometry.
      final List<StockItemRow> offcuts = (await stock.watchStock().first)
          .where((StockItemRow r) => r.isOffcut)
          .toList();
      expect(offcuts, hasLength(plan.offcuts.length));
      expect(offcuts, isNotEmpty,
          reason: 'the rectangular fixture leaves reusable remainders');

      // A second acceptance of the same plan never double-deducts.
      final StockOpResult again =
          await plans.acceptPlan(planId: planId, input: input, plan: plan);
      expect(again.status, StockOpStatus.alreadyApplied);
      expect(
        (await stock.watchStock().first)
            .singleWhere((StockItemRow r) => r.id == 's1')
            .quantity,
        2,
      );

      // ── Import into a quotation: quantities come from the plan ───────
      // Sheets actually used — derived from the accepted plan's
      // placements, not re-typed from any dimension.
      final int sheetsUsed = plan.placements
          .map((PiecePlacement p) => p.stockOrdinal)
          .toSet()
          .length;
      expect(sheetsUsed, greaterThan(0));

      final QuotationRow quote =
          await quotations.createDraft(currency: 'USD', title: 'Plate cut');
      await quotations.replaceLines(quote.id, <QuoteLineDraft>[
        QuoteLineDraft(
          kind: 'material',
          description: 'Plate 1000×1000 (cut-plan usage)',
          quantityMicros: sheetsUsed * 1000000,
          unit: 'sheet',
          unitPriceMinor: 4500,
          unitCostMinor: null,
          discountRatePpm: 0,
          currency: 'USD',
          sourceKind: 'stock',
          sourceRefId: 's1',
          sourceRevision: null,
          sortOrder: 0,
        ),
      ]);

      final QuotationRow imported = (await quotations.watchList().first)
          .singleWhere((QuotationRow r) => r.id == quote.id);
      expect(imported.subtotalMinor, sheetsUsed * 4500,
          reason: 'totals recomputed from the imported line');
      expect(imported.totalMinor, sheetsUsed * 4500);

      final List<QuoteLineRow> lines = await quotations.linesOf(quote.id);
      expect(lines.single.sourceKind, 'stock');
      expect(lines.single.sourceRefId, 's1');
      expect(lines.single.quantityMicros, sheetsUsed * 1000000);
    });
  });
}
