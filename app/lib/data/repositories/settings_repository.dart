/// Settings repository — the only thing that touches the `app_settings` table.
///
/// Same shape as [ProjectRepository]: feature code depends on the interface, never
/// on Drift, so widget tests substitute a fake and the persistence choice stays
/// swappable.
///
/// **Reads never write.** A missing row reads as [AppSettingsSnapshot.initial].
/// That distinction is the whole safety property of this class: nothing in a read
/// path can overwrite a preference, so repeated launches cannot reset one.
library;

import 'package:drift/drift.dart';

import '../../features/settings/domain/unit_system.dart';
import '../../features/workshop/domain/workshop_profile.dart';
import '../database/app_database.dart';
import '../database/tables.dart' show kAppSettingsRowId;

/// Raised when a preference could not be stored.
///
/// A typed failure rather than a swallowed exception: onboarding must not record
/// completion when the save failed, and to decide that it has to be able to tell
/// the difference. Swallowing here would produce an app that says "welcome back"
/// and then shows the welcome screen again.
class SettingsWriteFailure implements Exception {
  const SettingsWriteFailure(this.cause);

  final Object cause;

  @override
  String toString() => 'SettingsWriteFailure($cause)';
}

abstract interface class SettingsRepository {
  /// The stored preferences, live. Emits [AppSettingsSnapshot.initial] when the
  /// user has never changed anything, so callers never handle null.
  Stream<AppSettingsSnapshot> watch();

  /// Stores the measurement system. Throws [SettingsWriteFailure] if it could not
  /// be persisted.
  Future<void> setUnitSystem(UnitSystem system);

  /// Records that onboarding was finished or skipped, preserving any unit system
  /// already stored. Throws [SettingsWriteFailure] if it could not be persisted.
  Future<void> completeOnboarding();

  /// Stores the chosen system and records onboarding completion in one statement,
  /// so it is impossible to end up onboarded with the wrong units.
  Future<void> completeOnboardingWithUnit(UnitSystem system);

  // ── Phase 06: workshop profile + document numbering ──────────────────────

  /// The workshop profile (Phase 06). Emits an all-defaults profile when no
  /// settings row exists yet — reads never write.
  Stream<WorkshopProfile> watchWorkshopProfile();

  /// Replaces the profile *fields* (identity, defaults, terms, prefixes).
  /// Document sequences are NOT written from here: they only advance inside
  /// [issueDocumentNumber], so a profile edit can never rewind or skip a
  /// number.
  Future<void> saveWorkshopProfile(WorkshopProfile profile);

  /// Atomically claims the next number for [kind] (`Q-0001`, `INV-0001`,
  /// `RC-0001`) by advancing the stored sequence in one transaction. Two
  /// concurrent callers receive different numbers; a retry after a crash
  /// claims a fresh number rather than reusing one that may already be on a
  /// saved document.
  Future<String> issueDocumentNumber(DocumentKind kind);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<AppSettingsSnapshot> watch() {
    return _db.watchSettingsRow().map((AppSettingsRow? row) {
      if (row == null) return AppSettingsSnapshot.initial;
      return AppSettingsSnapshot(
        unitSystem: UnitSystem.fromStorage(row.unitSystem),
        onboardingCompleted: row.onboardingCompleted,
      );
    });
  }

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    try {
      await _db.setUnitSystem(system.storageValue, DateTime.now());
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  @override
  Future<void> completeOnboarding() async {
    try {
      await _db.setOnboardingCompleted(DateTime.now());
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {
    try {
      await _db.completeOnboarding(
        unitSystem: system.storageValue,
        now: DateTime.now(),
      );
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  static WorkshopProfile _profileFromRow(AppSettingsRow? row) {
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

  @override
  Stream<WorkshopProfile> watchWorkshopProfile() {
    return _db.watchSettingsRow().map(_profileFromRow);
  }

  @override
  Future<void> saveWorkshopProfile(WorkshopProfile profile) async {
    try {
      await _db.transaction(() async {
        final AppSettingsRow? current = await _db
            .select(_db.appSettings)
            .getSingleOrNull();
        final DateTime now = DateTime.now();
        if (current == null) {
          await _db.into(_db.appSettings).insert(
                AppSettingsCompanion.insert(
                  id: kAppSettingsRowId,
                  unitSystem: 'metric',
                  createdAt: now,
                  updatedAt: now,
                  workshopName: Value(profile.name),
                  workshopLogoPath: Value(profile.logoPath),
                  workshopAddress: Value(profile.address),
                  workshopPhone: Value(profile.phone),
                  workshopEmail: Value(profile.email),
                  workshopTaxId: Value(profile.taxId),
                  defaultCurrency: Value(profile.defaultCurrency),
                  quotationTerms: Value(profile.quotationTerms),
                  quoteValidityDays: Value(profile.validityDays),
                  paymentInstructions: Value(profile.paymentInstructions),
                  docQuotePrefix: Value(profile.quotePrefix),
                  docInvoicePrefix: Value(profile.invoicePrefix),
                  docReceiptPrefix: Value(profile.receiptPrefix),
                  docQuoteSeq: Value(profile.quoteSeq),
                  docInvoiceSeq: Value(profile.invoiceSeq),
                  docReceiptSeq: Value(profile.receiptSeq),
                ),
              );
          return;
        }
        await (_db.update(_db.appSettings)
              ..where(($AppSettingsTable t) =>
                  t.id.equals(kAppSettingsRowId)))
            .write(AppSettingsCompanion(
          workshopName: Value<String>(profile.name),
          workshopLogoPath: Value<String?>(profile.logoPath),
          workshopAddress: Value<String?>(profile.address),
          workshopPhone: Value<String?>(profile.phone),
          workshopEmail: Value<String?>(profile.email),
          workshopTaxId: Value<String?>(profile.taxId),
          defaultCurrency: Value<String>(profile.defaultCurrency),
          quotationTerms: Value<String>(profile.quotationTerms),
          quoteValidityDays: Value<int>(profile.validityDays),
          paymentInstructions: Value<String>(profile.paymentInstructions),
          docQuotePrefix: Value<String>(profile.quotePrefix),
          docInvoicePrefix: Value<String>(profile.invoicePrefix),
          docReceiptPrefix: Value<String>(profile.receiptPrefix),
          updatedAt: Value<DateTime>(now),
          // Sequences deliberately absent: only issueDocumentNumber moves
          // them, and only forward.
        ));
      });
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  @override
  Future<String> issueDocumentNumber(DocumentKind kind) async {
    try {
      return await _db.transaction(() async {
        final AppSettingsRow? current = await _db
            .select(_db.appSettings)
            .getSingleOrNull();
        final DateTime now = DateTime.now();
        if (current == null) {
          // A fresh install that never opened Settings still gets a valid
          // first number — with the schema defaults, nothing invented.
          const WorkshopProfile defaults = WorkshopProfile();
          final AppSettingsCompanion row = AppSettingsCompanion.insert(
            id: kAppSettingsRowId,
            unitSystem: 'metric',
            createdAt: now,
            updatedAt: now,
            docQuoteSeq: Value(kind == DocumentKind.quotation ? 1 : 0),
            docInvoiceSeq: Value(kind == DocumentKind.invoice ? 1 : 0),
            docReceiptSeq: Value(kind == DocumentKind.receipt ? 1 : 0),
          );
          await _db.into(_db.appSettings).insert(row);
          return WorkshopProfile.formatNumber(
            defaults.prefixFor(kind),
            1,
          );
        }
        final int currentSeq = currentSeqFor(current, kind);
        final int next = currentSeq + 1;
        await (_db.update(_db.appSettings)
              ..where(($AppSettingsTable t) =>
                  t.id.equals(kAppSettingsRowId)))
            .write(_seqCompanion(kind, next, now));
        final String prefix = switch (kind) {
          DocumentKind.quotation => current.docQuotePrefix,
          DocumentKind.invoice => current.docInvoicePrefix,
          DocumentKind.receipt => current.docReceiptPrefix,
        };
        return WorkshopProfile.formatNumber(prefix, next);
      });
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  static int currentSeqFor(AppSettingsRow row, DocumentKind kind) =>
      switch (kind) {
        DocumentKind.quotation => row.docQuoteSeq,
        DocumentKind.invoice => row.docInvoiceSeq,
        DocumentKind.receipt => row.docReceiptSeq,
      };

  static AppSettingsCompanion _seqCompanion(
    DocumentKind kind,
    int value,
    DateTime now,
  ) {
    final Value<int> seq = Value<int>(value);
    return switch (kind) {
      DocumentKind.quotation => AppSettingsCompanion(
          docQuoteSeq: seq,
          updatedAt: Value<DateTime>(now),
        ),
      DocumentKind.invoice => AppSettingsCompanion(
          docInvoiceSeq: seq,
          updatedAt: Value<DateTime>(now),
        ),
      DocumentKind.receipt => AppSettingsCompanion(
          docReceiptSeq: seq,
          updatedAt: Value<DateTime>(now),
        ),
    };
  }
}
