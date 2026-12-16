/// Customer repository — the only thing that touches the `customers` table
/// (Phase 06). Local rows only: no cloud, no contact scraping.
///
/// Deletion integrity is enforced here, not in the UI: a customer referenced
/// by any project, quotation or invoice record can only be archived, never
/// hard-deleted, so no issued document or project ever loses its link.
library;

import 'package:drift/drift.dart';

import '../../core/utils/id.dart';
import '../database/app_database.dart';

/// Thrown when a hard delete would strand a reference.
class CustomerInUseException implements Exception {
  const CustomerInUseException(this.projectCount, this.quotationCount,
      [this.invoiceCount = 0]);

  final int projectCount;
  final int quotationCount;
  final int invoiceCount;

  @override
  String toString() =>
      'CustomerInUseException(projects: $projectCount, '
      'quotations: $quotationCount, invoices: $invoiceCount)';
}

/// How many live records point at a customer.
class CustomerUsage {
  const CustomerUsage({
    required this.projectCount,
    required this.quotationCount,
    required this.invoiceCount,
  });

  final int projectCount;
  final int quotationCount;
  final int invoiceCount;

  bool get isReferenced =>
      projectCount > 0 || quotationCount > 0 || invoiceCount > 0;
}

abstract interface class CustomerRepository {
  /// Live (non-archived) customers, newest first; [search] matches name,
  /// business name, phone or email with a bounded LIKE.
  Stream<List<CustomerRow>> watchList({
    String search = '',
    bool includeArchived = false,
    int limit = 500,
  });

  Stream<CustomerRow?> watchById(String id);

  Future<CustomerRow> create({
    required String name,
    String? businessName,
    String? phone,
    String? email,
    String? address,
    String notes = '',
  });

  Future<void> update(
    String id, {
    required String name,
    String? businessName,
    String? phone,
    String? email,
    String? address,
    String notes = '',
  });

  /// Soft-archive. Historical quotations and projects keep their link; the
  /// list hides the row until "include archived" is on.
  Future<void> archive(String id);

  Future<void> unarchive(String id);

  /// Hard delete — only when nothing references the customer. Otherwise
  /// throws [CustomerInUseException] and the caller offers archive instead.
  Future<void> delete(String id);

  Future<CustomerUsage> usage(String id);
}

class DriftCustomerRepository implements CustomerRepository {
  DriftCustomerRepository(this._db);

  final AppDatabase _db;

  static String _escape(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  @override
  Stream<List<CustomerRow>> watchList({
    String search = '',
    bool includeArchived = false,
    int limit = 500,
  }) {
    final SelectStatement<$CustomersTable, CustomerRow> query =
        _db.select(_db.customers)
          ..orderBy(<OrderingTerm>[
            ($CustomersTable t) => OrderingTerm(
                expression: t.name.toLowerCase(), mode: OrderingMode.asc),
          ])
          ..limit(limit);
    if (!includeArchived) {
      query.where(($CustomersTable t) => t.archivedAt.isNull());
    }
    final String trimmed = search.trim();
    if (trimmed.isNotEmpty) {
      final String like = '%${_escape(trimmed)}%';
      // SQLite's LIKE is case-insensitive for ASCII — same rule the
      // catalogue search uses. No `.lower()`: the nullable columns have no
      // lower() operator in drift's expression API.
      query.where(($CustomersTable t) {
        return t.name.like(like, escapeChar: r'\') |
            t.businessName.like(like, escapeChar: r'\') |
            t.phone.like(like, escapeChar: r'\') |
            t.email.like(like, escapeChar: r'\');
      });
    }
    return query.watch();
  }

  @override
  Stream<CustomerRow?> watchById(String id) {
    return (_db.select(_db.customers)
          ..where(($CustomersTable t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  @override
  Future<CustomerRow> create({
    required String name,
    String? businessName,
    String? phone,
    String? email,
    String? address,
    String notes = '',
  }) async {
    final DateTime now = DateTime.now();
    final CustomerRow row = CustomerRow(
      id: newUuidV4(),
      name: name.trim(),
      businessName: _emptyToNull(businessName),
      phone: _emptyToNull(phone),
      email: _emptyToNull(email),
      address: _emptyToNull(address),
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
      archivedAt: null,
    );
    await _db.into(_db.customers).insert(row);
    return row;
  }

  @override
  Future<void> update(
    String id, {
    required String name,
    String? businessName,
    String? phone,
    String? email,
    String? address,
    String notes = '',
  }) async {
    await (_db.update(_db.customers)
          ..where(($CustomersTable t) => t.id.equals(id)))
        .write(CustomersCompanion(
      name: Value<String>(name.trim()),
      businessName: Value<String?>(_emptyToNull(businessName)),
      phone: Value<String?>(_emptyToNull(phone)),
      email: Value<String?>(_emptyToNull(email)),
      address: Value<String?>(_emptyToNull(address)),
      notes: Value<String>(notes.trim()),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }

  @override
  Future<void> archive(String id) async {
    await (_db.update(_db.customers)
          ..where(($CustomersTable t) => t.id.equals(id)))
        .write(CustomersCompanion(
      archivedAt: Value<DateTime>(DateTime.now()),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }

  @override
  Future<void> unarchive(String id) async {
    await (_db.update(_db.customers)
          ..where(($CustomersTable t) => t.id.equals(id)))
        .write(CustomersCompanion(
      archivedAt: Value<DateTime?>(null),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }

  @override
  Future<CustomerUsage> usage(String id) async {
    final int projects = await (_db.select(_db.projects)
          ..where(($ProjectsTable t) => t.customerId.equals(id))
          ..limit(1))
        .get()
        .then((List<ProjectRow> rows) => rows.length);
    final int quotations = await (_db.select(_db.quotations)
          ..where(($QuotationsTable t) => t.customerId.equals(id))
          ..limit(1))
        .get()
        .then((List<QuotationRow> rows) => rows.length);
    final int invoices = await (_db.select(_db.invoices)
          ..where(($InvoicesTable t) => t.customerId.equals(id))
          ..limit(1))
        .get()
        .then((List<InvoiceRow> rows) => rows.length);
    return CustomerUsage(
      projectCount: projects,
      quotationCount: quotations,
      invoiceCount: invoices,
    );
  }

  @override
  Future<void> delete(String id) async {
    final CustomerUsage used = await usage(id);
    if (used.isReferenced) {
      throw CustomerInUseException(
          used.projectCount, used.quotationCount, used.invoiceCount);
    }
    await (_db.delete(_db.customers)
          ..where(($CustomersTable t) => t.id.equals(id)))
        .go();
  }

  static String? _emptyToNull(String? value) {
    final String trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
