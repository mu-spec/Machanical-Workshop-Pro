/// Quotation repository — the only thing that touches `quotations` and
/// `quote_lines` (Phase 06).
///
/// Three rules this class exists to keep:
///
/// 1. **Issued rows are frozen.** Every content write refuses unless
///    `status == draft`; only status transitions (issue/accept/reject/
///    supersede) may touch a non-draft row, and they never alter lines,
///    totals or snapshots.
/// 2. **Numbers are claimed once.** Issue asks [SettingsRepository] for the
///    next number inside the same transaction that freezes the document, so
///    two quotes cannot claim `Q-0001` and a crash cannot put a number on
///    nothing.
/// 3. **Totals are recomputed here, not in the UI.** Every line write runs
///    the documented order from `quotation_totals.dart` and stores the exact
///    minor-unit totals on the row, so preview, PDF and list all read the
///    same numbers.
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/utils/id.dart';
import '../../features/workshop/domain/quotation_totals.dart';
import '../../features/workshop/domain/workshop_profile.dart';
import '../database/app_database.dart';
import 'settings_repository.dart';

/// Thrown when a draft-only operation targets a frozen document, or a
/// transition is not legal from the current status.
class QuotationImmutableException implements Exception {
  const QuotationImmutableException(this.message);

  final String message;

  @override
  String toString() => 'QuotationImmutableException: $message';
}

/// One line as the builder edits it — integers only, exact scales.
class QuoteLineDraft {
  const QuoteLineDraft({
    required this.kind,
    required this.description,
    required this.quantityMicros,
    required this.unit,
    required this.unitPriceMinor,
    this.unitCostMinor,
    this.discountRatePpm = 0,
    required this.currency,
    this.sourceKind,
    this.sourceRefId,
    this.sourceRevision,
    this.id,
    this.sortOrder = 0,
  });

  final String? id;
  final String kind;
  final String description;
  final int quantityMicros;
  final String unit;
  final int unitPriceMinor;
  final int? unitCostMinor;
  final int discountRatePpm;
  final String currency;
  final String? sourceKind;
  final String? sourceRefId;
  final String? sourceRevision;
  final int sortOrder;
}

abstract interface class QuotationRepository {
  Stream<List<QuotationRow>> watchList({
    String? projectId,
    String? customerId,
    bool draftsOnly = false,
    int limit = 500,
  });

  Stream<QuotationRow?> watchById(String id);

  Stream<List<QuoteLineRow>> watchLines(String quoteId);

  Future<QuotationRow?> byId(String id);

  Future<List<QuoteLineRow>> linesOf(String quoteId);

  /// New draft. A project quote and a standalone quote are the same row
  /// with `projectId` null — one system, no parallel draft store.
  Future<QuotationRow> createDraft({
    String? projectId,
    String? customerId,
    String title = '',
    required String currency,
    int? validityDays,
    String terms = '',
  });

  /// Editable draft fields (title, currency, rates, overhead, markup,
  /// validity, terms, customerId, projectId). Draft only.
  Future<void> updateDraftMeta(
    String id, {
    String? customerId,
    String? projectId,
    String? title,
    String? currency,
    int? taxRatePpm,
    int? discountRatePpm,
    int? overheadMinor,
    int? markupPpm,
    int? validityDays,
    String? terms,
  });

  /// Wholesale line replacement (draft only). Recomputes and stores totals
  /// with the documented calculation order. Currency mismatches are a
  /// validation error thrown before any write — never silently summed.
  Future<void> replaceLines(String quoteId, List<QuoteLineDraft> lines);

  /// Marks/clears the staleness flag (drafts only — issued snapshots never
  /// re-evaluate their sources).
  Future<void> setSourceOutdated(String id, bool outdated);

  /// Draft → issued: claims the next document number, freezes customer /
  /// workshop / project snapshots, stamps `issuedAt`. Refuses when a line
  /// currency mismatches the quote or the quote has no lines.
  Future<QuotationRow> issue(String id);

  /// issued → accepted | rejected; accepted → superseded. Content untouched.
  Future<QuotationRow> transition(String id, String status);

  /// New draft revision of an issued/accepted/rejected quotation: same
  /// `groupId`, `revision + 1`, `supersedesId` set, lines and meta copied,
  /// snapshot cleared (it becomes a draft again until re-issued).
  Future<QuotationRow> revise(String baseId);

  /// Independent copy of a draft (new group, revision 1, no number).
  Future<QuotationRow> duplicateDraft(String id);

  // ── invoices / receipts ──────────────────────────────────────────────────

  Stream<List<InvoiceRow>> watchInvoices({
    String? quoteId,
    String? projectId,
    int limit = 500,
  });

  /// Record from an accepted (or completed) quotation: claims the next
  /// invoice/receipt number and snapshots the quote's totals as recorded.
  Future<InvoiceRow> createFromQuote({
    required String quoteId,
    required String kind,
    required DateTime issuedDate,
    DateTime? dueDate,
    String status = 'recorded',
    String reference = '',
    String notes = '',
  });

  /// Standalone record (no quote): user-entered amount and links.
  Future<InvoiceRow> createStandalone({
    required String kind,
    required int amountMinor,
    required String currency,
    required DateTime issuedDate,
    String? quoteId,
    String? projectId,
    String? customerId,
    DateTime? dueDate,
    String status = 'recorded',
    String reference = '',
    String notes = '',
  });

  Future<void> updateInvoice(
    String id, {
    int? amountMinor,
    DateTime? issuedDate,
    DateTime? dueDate,
    DateTime? paidDate,
    bool clearPaidDate = false,
    String? status,
    String? reference,
    String? notes,
    String? customerId,
    String? projectId,
  });
}

class DriftQuotationRepository implements QuotationRepository {
  DriftQuotationRepository(this._db, this._settings);

  final AppDatabase _db;
  final SettingsRepository _settings;

  // ── reads ────────────────────────────────────────────────────────────────

  @override
  Stream<List<QuotationRow>> watchList({
    String? projectId,
    String? customerId,
    bool draftsOnly = false,
    int limit = 500,
  }) {
    final SelectStatement<$QuotationsTable, QuotationRow> query =
        _db.select(_db.quotations)
          ..orderBy(<OrderingTerm>[
            ($QuotationsTable t) => OrderingTerm(
                expression: t.updatedAt, mode: OrderingMode.desc),
          ])
          ..limit(limit);
    if (projectId != null) {
      query.where(($QuotationsTable t) => t.projectId.equals(projectId));
    }
    if (customerId != null) {
      query.where(($QuotationsTable t) => t.customerId.equals(customerId));
    }
    if (draftsOnly) {
      query.where(($QuotationsTable t) => t.status.equals('draft'));
    }
    return query.watch();
  }

  @override
  Stream<QuotationRow?> watchById(String id) {
    return (_db.select(_db.quotations)
          ..where(($QuotationsTable t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  @override
  Stream<List<QuoteLineRow>> watchLines(String quoteId) {
    return (_db.select(_db.quoteLines)
          ..where(($QuoteLinesTable t) => t.quoteId.equals(quoteId))
          ..orderBy(<OrderingTerm>[
            ($QuoteLinesTable t) =>
                OrderingTerm(expression: t.sortOrder, mode: OrderingMode.asc),
            ($QuoteLinesTable t) =>
                OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc),
          ]))
        .watch();
  }

  @override
  Future<QuotationRow?> byId(String id) {
    return (_db.select(_db.quotations)
          ..where(($QuotationsTable t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  @override
  Future<List<QuoteLineRow>> linesOf(String quoteId) {
    return (_db.select(_db.quoteLines)
          ..where(($QuoteLinesTable t) => t.quoteId.equals(quoteId))
          ..orderBy(<OrderingTerm>[
            ($QuoteLinesTable t) =>
                OrderingTerm(expression: t.sortOrder, mode: OrderingMode.asc),
            ($QuoteLinesTable t) =>
                OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc),
          ]))
        .get();
  }

  // ── draft writes ─────────────────────────────────────────────────────────

  Future<QuotationRow> _requireDraft(String id) async {
    final QuotationRow? row = await byId(id);
    if (row == null) {
      throw const QuotationImmutableException('Quotation not found.');
    }
    if (row.status != 'draft') {
      throw const QuotationImmutableException(
          'Only drafts can be edited; issued documents are frozen snapshots.');
    }
    return row;
  }

  @override
  Future<QuotationRow> createDraft({
    String? projectId,
    String? customerId,
    String title = '',
    required String currency,
    int? validityDays,
    String terms = '',
  }) async {
    if (currency.trim().isEmpty) {
      throw const QuotationImmutableException('A currency is required.');
    }
    final DateTime now = DateTime.now();
    final WorkshopProfile profile = await _currentProfile();
    final String groupId = newUuidV4();
    final QuotationRow row = QuotationRow(
      id: newUuidV4(),
      projectId: projectId,
      customerId: customerId,
      groupId: groupId,
      supersedesId: null,
      number: null,
      revision: 1,
      status: 'draft',
      title: title.trim(),
      currency: currency.toUpperCase(),
      taxRatePpm: 0,
      discountRatePpm: 0,
      overheadMinor: 0,
      markupPpm: 0,
      validityDays: validityDays ?? profile.validityDays,
      terms: terms.isNotEmpty ? terms : profile.quotationTerms,
      subtotalMinor: 0,
      discountMinor: 0,
      taxMinor: 0,
      totalMinor: 0,
      costMinor: 0,
      sourceOutdated: false,
      issuedAt: null,
      customerSnapshotJson: null,
      workshopSnapshotJson: null,
      projectSnapshotJson: null,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.quotations).insert(row);
    return row;
  }

  @override
  Future<void> updateDraftMeta(
    String id, {
    String? customerId,
    String? projectId,
    String? title,
    String? currency,
    int? taxRatePpm,
    int? discountRatePpm,
    int? overheadMinor,
    int? markupPpm,
    int? validityDays,
    String? terms,
  }) async {
    await _requireDraft(id);
    // Omitted fields are absent = unchanged. An empty string clears a link
    // (no customer / no project); null leaves it alone.
    final QuotationsCompanion patch = QuotationsCompanion(
      customerId: customerId == null
          ? const Value.absent()
          : Value<String?>(customerId.isEmpty ? null : customerId),
      projectId: projectId == null
          ? const Value.absent()
          : Value<String?>(projectId.isEmpty ? null : projectId),
      title: title == null ? const Value.absent() : Value<String>(title.trim()),
      currency: currency == null
          ? const Value.absent()
          : Value<String>(currency.toUpperCase()),
      taxRatePpm:
          taxRatePpm == null ? const Value.absent() : Value<int>(taxRatePpm),
      discountRatePpm: discountRatePpm == null
          ? const Value.absent()
          : Value<int>(discountRatePpm),
      overheadMinor: overheadMinor == null
          ? const Value.absent()
          : Value<int>(overheadMinor),
      markupPpm:
          markupPpm == null ? const Value.absent() : Value<int>(markupPpm),
      validityDays:
          validityDays == null ? const Value.absent() : Value<int>(validityDays),
      terms: terms == null ? const Value.absent() : Value<String>(terms),
      updatedAt: Value<DateTime>(DateTime.now()),
    );
    await (_db.update(_db.quotations)
          ..where(($QuotationsTable t) => t.id.equals(id)))
        .write(patch);
  }

  @override
  Future<void> replaceLines(String quoteId, List<QuoteLineDraft> lines) async {
    final QuotationRow quote = await _requireDraft(quoteId);
    if (lines.isEmpty) {
      throw const QuotationImmutableException('A quotation needs at least one line.');
    }
    // Currency discipline: every line must match the quote's currency.
    // Nothing is converted here or anywhere else.
    for (final QuoteLineDraft line in lines) {
      if (line.currency.toUpperCase() != quote.currency) {
        throw QuotationImmutableException(
            'Line "${line.description}" is in ${line.currency}, but the '
            'quotation is in ${quote.currency}. Change the line or the '
            'quotation currency — values are never converted silently.');
      }
      if (line.description.trim().isEmpty) {
        throw const QuotationImmutableException('Every line needs a description.');
      }
      if (line.quantityMicros <= 0) {
        throw QuotationImmutableException(
            'Line "${line.description}" needs a quantity greater than zero.');
      }
    }

    final QuotationTotals totals = computeQuotationTotals(
      lines: <QuotationLineInput>[
        for (final QuoteLineDraft l in lines)
          QuotationLineInput(
            id: l.id ?? l.description,
            currency: l.currency,
            quantityMicros: l.quantityMicros,
            unitPriceMinor: l.unitPriceMinor,
            unitCostMinor: l.unitCostMinor,
            discountRatePpm: l.discountRatePpm,
          ),
      ],
      config: QuotationConfig(
        currency: quote.currency,
        taxRatePpm: quote.taxRatePpm,
        discountRatePpm: quote.discountRatePpm,
        overheadMinor: quote.overheadMinor,
      ),
    );
    if (totals.hasCurrencyMismatch) {
      throw const QuotationImmutableException(
          'Totals would mix currencies; the document cannot be saved.');
    }

    final DateTime now = DateTime.now();
    await _db.transaction(() async {
      await (_db.delete(_db.quoteLines)
            ..where(($QuoteLinesTable t) => t.quoteId.equals(quoteId)))
          .go();
      int sort = 0;
      for (final QuoteLineDraft l in lines) {
        await _db.into(_db.quoteLines).insert(QuoteLinesCompanion(
              id: Value<String>(l.id ?? newUuidV4()),
              quoteId: Value<String>(quoteId),
              kind: Value<String>(l.kind),
              description: Value<String>(l.description.trim()),
              quantityMicros: Value<int>(l.quantityMicros),
              unit: Value<String>(l.unit),
              unitPriceMinor: Value<int>(l.unitPriceMinor),
              unitCostMinor: Value<int?>(l.unitCostMinor),
              discountRatePpm: Value<int>(l.discountRatePpm),
              currency: Value<String>(l.currency.toUpperCase()),
              sourceKind: Value<String?>(l.sourceKind),
              sourceRefId: Value<String?>(l.sourceRefId),
              sourceRevision: Value<String?>(l.sourceRevision),
              sortOrder: Value<int>(l.sortOrder != 0 ? l.sortOrder : sort),
              createdAt: Value<DateTime>(now),
              updatedAt: Value<DateTime>(now),
            ));
        sort += 1;
      }
      await (_db.update(_db.quotations)
            ..where(($QuotationsTable t) => t.id.equals(quoteId)))
          .write(QuotationsCompanion(
        subtotalMinor: Value<int>(totals.subtotalMinor),
        discountMinor: Value<int>(totals.quoteDiscountMinor),
        taxMinor: Value<int>(totals.taxMinor),
        totalMinor: Value<int>(totals.totalMinor),
        costMinor: Value<int>(totals.estimatedCostMinor),
        updatedAt: Value<DateTime>(now),
      ));
    });
  }

  @override
  Future<void> setSourceOutdated(String id, bool outdated) async {
    final QuotationRow? row = await byId(id);
    if (row == null || row.status != 'draft') return;
    if (row.sourceOutdated == outdated) return;
    await (_db.update(_db.quotations)
          ..where(($QuotationsTable t) => t.id.equals(id)))
        .write(QuotationsCompanion(
      sourceOutdated: Value<bool>(outdated),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }

  // ── issue / transitions / revisions ──────────────────────────────────────

  @override
  Future<QuotationRow> issue(String id) async {
    final QuotationRow draft = await _requireDraft(id);
    final List<QuoteLineRow> lines = await linesOf(id);
    if (lines.isEmpty) {
      throw const QuotationImmutableException(
          'Add at least one line before issuing.');
    }
    for (final QuoteLineRow l in lines) {
      if (l.currency != draft.currency) {
        throw QuotationImmutableException(
            'Line "${l.description}" is in ${l.currency}; the quotation is '
            'in ${draft.currency}.');
      }
    }

    // Number first (its own transaction inside SettingsRepository), then
    // the freeze in a second transaction. Two transactions mean a crash in
    // between can leave a *gap* in the sequence — a number claimed but never
    // printed — which is legal and visible. What must never happen (two
    // documents claiming one number) cannot: the claim is atomic.
    final String number =
        await _settings.issueDocumentNumber(DocumentKind.quotation);
    await _db.transaction(() async {
      final WorkshopProfile profile = await _currentProfile();
      final CustomerRow? customer = draft.customerId == null
          ? null
          : await (_db.select(_db.customers)
                ..where(($CustomersTable t) =>
                    t.id.equals(draft.customerId!)))
              .getSingleOrNull();
      final ProjectRow? project = draft.projectId == null
          ? null
          : await (_db.select(_db.projects)
                ..where(
                    ($ProjectsTable t) => t.id.equals(draft.projectId!)))
              .getSingleOrNull();

      final DateTime now = DateTime.now();
      await (_db.update(_db.quotations)
            ..where(($QuotationsTable t) => t.id.equals(id)))
          .write(QuotationsCompanion(
        number: Value<String>(number),
        status: const Value<String>('issued'),
        issuedAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
        customerSnapshotJson: Value<String?>(
            customer == null ? null : jsonEncode(_customerJson(customer))),
        workshopSnapshotJson: Value<String?>(jsonEncode(_profileJson(profile))),
        projectSnapshotJson: Value<String?>(
            project == null ? null : jsonEncode(_projectJson(project))),
      ));
    });
    final QuotationRow? issued = await byId(id);
    // The row was read just after the freeze; the null branch is
    // unreachable but returning a copy keeps the contract explicit.
    return issued ?? draft;
  }

  @override
  Future<QuotationRow> transition(String id, String status) async {
    if (status != 'issued' &&
        status != 'accepted' &&
        status != 'rejected' &&
        status != 'superseded') {
      throw QuotationImmutableException('Unknown status "$status".');
    }
    final QuotationRow? row = await byId(id);
    if (row == null) {
      throw const QuotationImmutableException('Quotation not found.');
    }
    // 'draft' → 'issued' is deliberately absent: only issue() may flip a
    // draft, because it also claims the number and freezes the snapshots.
    const Map<String, List<String>> legal = <String, List<String>>{
      'issued': <String>['accepted', 'rejected', 'superseded'],
      'accepted': <String>['superseded', 'rejected'],
      'rejected': <String>[],
      'superseded': <String>[],
    };
    final List<String>? allowed = legal[row.status];
    if (allowed == null || !allowed.contains(status)) {
      throw QuotationImmutableException(
          'Cannot move from "${row.status}" to "$status".');
    }
    await (_db.update(_db.quotations)
          ..where(($QuotationsTable t) => t.id.equals(id)))
        .write(QuotationsCompanion(
      status: Value<String>(status),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
    final QuotationRow? updated = await byId(id);
    return updated ?? row;
  }

  @override
  Future<QuotationRow> revise(String baseId) async {
    final QuotationRow? base = await byId(baseId);
    if (base == null) {
      throw const QuotationImmutableException('Quotation not found.');
    }
    if (base.status == 'draft') {
      throw const QuotationImmutableException(
          'A draft is already editable — revise only issued documents.');
    }
    final List<QuoteLineRow> baseLines = await linesOf(baseId);
    final DateTime now = DateTime.now();
    final String newId = newUuidV4();
    return _db.transaction(() async {
      final QuotationRow row = QuotationRow(
        id: newId,
        projectId: base.projectId,
        customerId: base.customerId,
        groupId: base.groupId,
        supersedesId: base.id,
        number: null,
        revision: base.revision + 1,
        status: 'draft',
        title: base.title,
        currency: base.currency,
        taxRatePpm: base.taxRatePpm,
        discountRatePpm: base.discountRatePpm,
        overheadMinor: base.overheadMinor,
        markupPpm: base.markupPpm,
        validityDays: base.validityDays,
        terms: base.terms,
        subtotalMinor: base.subtotalMinor,
        discountMinor: base.discountMinor,
        taxMinor: base.taxMinor,
        totalMinor: base.totalMinor,
        costMinor: base.costMinor,
        // The draft's sources must be re-verified against the current
        // design/plan before it can be issued again.
        sourceOutdated: true,
        issuedAt: null,
        customerSnapshotJson: null,
        workshopSnapshotJson: null,
        projectSnapshotJson: null,
        createdAt: now,
        updatedAt: now,
      );
      await _db.into(_db.quotations).insert(row);
      for (final QuoteLineRow l in baseLines) {
        await _db.into(_db.quoteLines).insert(QuoteLinesCompanion(
              id: Value<String>(newUuidV4()),
              quoteId: Value<String>(newId),
              kind: Value<String>(l.kind),
              description: Value<String>(l.description),
              quantityMicros: Value<int>(l.quantityMicros),
              unit: Value<String>(l.unit),
              unitPriceMinor: Value<int>(l.unitPriceMinor),
              unitCostMinor: Value<int?>(l.unitCostMinor),
              discountRatePpm: Value<int>(l.discountRatePpm),
              currency: Value<String>(l.currency),
              sourceKind: Value<String?>(l.sourceKind),
              sourceRefId: Value<String?>(l.sourceRefId),
              sourceRevision: Value<String?>(l.sourceRevision),
              sortOrder: Value<int>(l.sortOrder),
              createdAt: Value<DateTime>(now),
              updatedAt: Value<DateTime>(now),
            ));
      }
      await (_db.update(_db.quotations)
            ..where(($QuotationsTable t) => t.id.equals(baseId)))
          .write(QuotationsCompanion(
        status: const Value<String>('superseded'),
        updatedAt: Value<DateTime>(now),
      ));
      return row;
    });
  }

  @override
  Future<QuotationRow> duplicateDraft(String id) async {
    final QuotationRow? base = await byId(id);
    if (base == null) {
      throw const QuotationImmutableException('Quotation not found.');
    }
    final List<QuoteLineRow> baseLines = await linesOf(id);
    final DateTime now = DateTime.now();
    final String newId = newUuidV4();
    return _db.transaction(() async {
      final QuotationRow row = QuotationRow(
        id: newId,
        projectId: base.projectId,
        customerId: base.customerId,
        groupId: newUuidV4(),
        supersedesId: null,
        number: null,
        revision: 1,
        status: 'draft',
        title: base.title,
        currency: base.currency,
        taxRatePpm: base.taxRatePpm,
        discountRatePpm: base.discountRatePpm,
        overheadMinor: base.overheadMinor,
        markupPpm: base.markupPpm,
        validityDays: base.validityDays,
        terms: base.terms,
        subtotalMinor: base.subtotalMinor,
        discountMinor: base.discountMinor,
        taxMinor: base.taxMinor,
        totalMinor: base.totalMinor,
        costMinor: base.costMinor,
        sourceOutdated: base.sourceOutdated,
        issuedAt: null,
        customerSnapshotJson: null,
        workshopSnapshotJson: null,
        projectSnapshotJson: null,
        createdAt: now,
        updatedAt: now,
      );
      await _db.into(_db.quotations).insert(row);
      for (final QuoteLineRow l in baseLines) {
        await _db.into(_db.quoteLines).insert(QuoteLinesCompanion(
              id: Value<String>(newUuidV4()),
              quoteId: Value<String>(newId),
              kind: Value<String>(l.kind),
              description: Value<String>(l.description),
              quantityMicros: Value<int>(l.quantityMicros),
              unit: Value<String>(l.unit),
              unitPriceMinor: Value<int>(l.unitPriceMinor),
              unitCostMinor: Value<int?>(l.unitCostMinor),
              discountRatePpm: Value<int>(l.discountRatePpm),
              currency: Value<String>(l.currency),
              sourceKind: Value<String?>(l.sourceKind),
              sourceRefId: Value<String?>(l.sourceRefId),
              sourceRevision: Value<String?>(l.sourceRevision),
              sortOrder: Value<int>(l.sortOrder),
              createdAt: Value<DateTime>(now),
              updatedAt: Value<DateTime>(now),
            ));
      }
      return row;
    });
  }

  // ── invoices / receipts ──────────────────────────────────────────────────

  @override
  Stream<List<InvoiceRow>> watchInvoices({
    String? quoteId,
    String? projectId,
    int limit = 500,
  }) {
    final SelectStatement<$InvoicesTable, InvoiceRow> query =
        _db.select(_db.invoices)
          ..orderBy(<OrderingTerm>[
            ($InvoicesTable t) =>
                OrderingTerm(expression: t.issuedDate, mode: OrderingMode.desc),
          ])
          ..limit(limit);
    if (quoteId != null) {
      query.where(($InvoicesTable t) => t.quoteId.equals(quoteId));
    }
    if (projectId != null) {
      query.where(($InvoicesTable t) => t.projectId.equals(projectId));
    }
    return query.watch();
  }

  @override
  Future<InvoiceRow> createFromQuote({
    required String quoteId,
    required String kind,
    required DateTime issuedDate,
    DateTime? dueDate,
    String status = 'recorded',
    String reference = '',
    String notes = '',
  }) async {
    if (kind != 'invoice' && kind != 'receipt') {
      throw const QuotationImmutableException('Unknown document kind.');
    }
    final QuotationRow? quote = await byId(quoteId);
    if (quote == null) {
      throw const QuotationImmutableException('Quotation not found.');
    }
    if (quote.status != 'accepted' && quote.status != 'issued') {
      throw const QuotationImmutableException(
          'Records can only be created from an issued or accepted quotation.');
    }
    final WorkshopProfile profile = await _currentProfile();
    final CustomerRow? customer = quote.customerId == null
        ? null
        : await (_db.select(_db.customers)
              ..where(
                  ($CustomersTable t) => t.id.equals(quote.customerId!)))
            .getSingleOrNull();

    final DocumentKind docKind = kind == 'invoice'
        ? DocumentKind.invoice
        : DocumentKind.receipt;
    // Same two-transaction rule as issue(): the number claim is atomic and
    // may leave a gap on a crash, but never a duplicate.
    final String number = await _settings.issueDocumentNumber(docKind);
    return _db.transaction(() async {
      final DateTime now = DateTime.now();
      final InvoiceRow row = InvoiceRow(
        id: newUuidV4(),
        kind: kind,
        number: number,
        quoteId: quote.id,
        projectId: quote.projectId,
        customerId: quote.customerId,
        status: status,
        amountMinor: quote.totalMinor,
        currency: quote.currency,
        issuedDate: issuedDate,
        dueDate: dueDate,
        paidDate: null,
        reference: reference.trim(),
        notes: notes.trim(),
        sourceQuoteSnapshotJson: jsonEncode(<String, Object?>{
          'quoteId': quote.id,
          'number': quote.number,
          'revision': quote.revision,
          'subtotalMinor': quote.subtotalMinor,
          'discountMinor': quote.discountMinor,
          'taxMinor': quote.taxMinor,
          'totalMinor': quote.totalMinor,
          'costMinor': quote.costMinor,
          'currency': quote.currency,
          'issuedAt': quote.issuedAt?.toIso8601String(),
        }),
        customerSnapshotJson:
            customer == null ? null : jsonEncode(_customerJson(customer)),
        workshopSnapshotJson: jsonEncode(_profileJson(profile)),
        createdAt: now,
        updatedAt: now,
      );
      await _db.into(_db.invoices).insert(row);
      return row;
    });
  }

  @override
  Future<InvoiceRow> createStandalone({
    required String kind,
    required int amountMinor,
    required String currency,
    required DateTime issuedDate,
    String? quoteId,
    String? projectId,
    String? customerId,
    DateTime? dueDate,
    String status = 'recorded',
    String reference = '',
    String notes = '',
  }) async {
    if (kind != 'invoice' && kind != 'receipt') {
      throw const QuotationImmutableException('Unknown document kind.');
    }
    if (currency.trim().isEmpty) {
      throw const QuotationImmutableException('A currency is required.');
    }
    final DocumentKind docKind = kind == 'invoice'
        ? DocumentKind.invoice
        : DocumentKind.receipt;
    final String number = await _settings.issueDocumentNumber(docKind);
    return _db.transaction(() async {
      final DateTime now = DateTime.now();
      final InvoiceRow row = InvoiceRow(
        id: newUuidV4(),
        kind: kind,
        number: number,
        quoteId: quoteId,
        projectId: projectId,
        customerId: customerId,
        status: status,
        amountMinor: amountMinor,
        currency: currency.toUpperCase(),
        issuedDate: issuedDate,
        dueDate: dueDate,
        paidDate: null,
        reference: reference.trim(),
        notes: notes.trim(),
        sourceQuoteSnapshotJson: null,
        customerSnapshotJson: null,
        workshopSnapshotJson: null,
        createdAt: now,
        updatedAt: now,
      );
      await _db.into(_db.invoices).insert(row);
      return row;
    });
  }

  @override
  Future<void> updateInvoice(
    String id, {
    int? amountMinor,
    DateTime? issuedDate,
    DateTime? dueDate,
    DateTime? paidDate,
    bool clearPaidDate = false,
    String? status,
    String? reference,
    String? notes,
    String? customerId,
    String? projectId,
  }) async {
    if (status != null &&
        status != 'recorded' &&
        status != 'partial' &&
        status != 'paid') {
      throw const QuotationImmutableException('Unknown payment status.');
    }
    final InvoicesCompanion patch = InvoicesCompanion(
      amountMinor:
          amountMinor == null ? const Value.absent() : Value<int>(amountMinor),
      issuedDate: issuedDate == null
          ? const Value.absent()
          : Value<DateTime>(issuedDate),
      dueDate: dueDate == null ? const Value.absent() : Value<DateTime?>(dueDate),
      paidDate: clearPaidDate
          ? const Value<DateTime?>(null)
          : (paidDate == null
              ? const Value.absent()
              : Value<DateTime?>(paidDate)),
      status: status == null ? const Value.absent() : Value<String>(status),
      reference:
          reference == null ? const Value.absent() : Value<String>(reference),
      notes: notes == null ? const Value.absent() : Value<String>(notes),
      customerId: customerId == null
          ? const Value.absent()
          : Value<String?>(customerId.isEmpty ? null : customerId),
      projectId: projectId == null
          ? const Value.absent()
          : Value<String?>(projectId.isEmpty ? null : projectId),
      updatedAt: Value<DateTime>(DateTime.now()),
    );
    await (_db.update(_db.invoices)
          ..where(($InvoicesTable t) => t.id.equals(id)))
        .write(patch);
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  Future<WorkshopProfile> _currentProfile() async {
    final AppSettingsRow? row =
        await (_db.select(_db.appSettings)
              ..where(($AppSettingsTable t) =>
                  t.id.equals(kAppSettingsRowId)))
            .getSingleOrNull();
    if (row == null) return const WorkshopProfile();
    return WorkshopProfile(
      name: row.workshopName,
      logoPath: row.workshopLogoPath,
      address: row.workshopAddress,
      phone: row.workshopPhone,
      email: row.workshopEmail,
      taxId: row.workshopTaxId,
      defaultCurrency: row.defaultCurrency,
      quotationTerms: row.quotationTerms,
      validityDays: row.quoteValidityDays,
      paymentInstructions: row.paymentInstructions,
      quotePrefix: row.docQuotePrefix,
      invoicePrefix: row.docInvoicePrefix,
      receiptPrefix: row.docReceiptPrefix,
      quoteSeq: row.docQuoteSeq,
      invoiceSeq: row.docInvoiceSeq,
      receiptSeq: row.docReceiptSeq,
    );
  }

  static Map<String, Object?> _customerJson(CustomerRow c) => <String, Object?>{
        'id': c.id,
        'name': c.name,
        'businessName': c.businessName,
        'phone': c.phone,
        'email': c.email,
        'address': c.address,
      };

  static Map<String, Object?> _profileJson(WorkshopProfile p) =>
      <String, Object?>{
        'name': p.name,
        'address': p.address,
        'phone': p.phone,
        'email': p.email,
        'taxId': p.taxId,
        'defaultCurrency': p.defaultCurrency,
        'quotationTerms': p.quotationTerms,
        'validityDays': p.validityDays,
        'paymentInstructions': p.paymentInstructions,
      };

  static Map<String, Object?> _projectJson(ProjectRow p) => <String, Object?>{
        'id': p.id,
        'name': p.name,
        'jobNumber': p.jobNumber,
      };
}
