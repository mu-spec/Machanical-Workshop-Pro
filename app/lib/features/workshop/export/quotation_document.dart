/// The single quotation document model (m54): preview, PDF and any text
/// export all render *this*, so what the user previews is byte-for-byte the
/// layout that gets written — the approved spec's "preview must match the
/// exported file" requirement, by construction.
///
/// Issued rows render from their frozen snapshots (customer, workshop,
/// project JSON); drafts render live values with an honest "DRAFT" mark.
/// Money is formatted through the exact money engine — never a double.
library;

import 'dart:convert';

import '../../../data/database/app_database.dart';
import '../domain/quotation_totals.dart';
import '../domain/money.dart';
import '../../home/domain/project.dart';
import '../domain/workshop_profile.dart';
import 'text_pdf.dart';

class QuotationLineView {
  const QuotationLineView({
    required this.kindLabel,
    required this.description,
    required this.quantityText,
    required this.unit,
    required this.unitPriceText,
    required this.discountText,
    required this.amountText,
  });

  final String kindLabel;
  final String description;
  final String quantityText;
  final String unit;
  final String unitPriceText;
  final String discountText;
  final String amountText;
}

class QuotationTotalsView {
  const QuotationTotalsView({
    required this.subtotalText,
    required this.discountText,
    required this.taxText,
    required this.overheadText,
    required this.totalText,
    required this.currency,
    required this.hasMarkup,
    required this.markupText,
    required this.marginText,
    required this.costText,
  });

  final String subtotalText;
  final String discountText;
  final String taxText;
  final String overheadText;
  final String totalText;
  final String currency;
  final bool hasMarkup;
  final String markupText;
  final String marginText;
  final String costText;
}

class QuotationDocument {
  const QuotationDocument({
    required this.numberLine,
    required this.revisionText,
    required this.status,
    required this.issuedDateText,
    required this.validityText,
    required this.title,
    required this.workshopLines,
    required this.customerTitle,
    required this.customerLines,
    required this.projectLine,
    required this.lines,
    required this.totals,
    required this.terms,
    required this.paymentInstructions,
    required this.currency,
    required this.isDraft,
    required this.outdated,
  });

  /// "Q-0001" or "Not issued yet" for drafts.
  final String numberLine;
  final String revisionText;
  final String status;
  final String issuedDateText;
  final String validityText;
  final String title;
  final List<String> workshopLines;
  final String customerTitle;
  final List<String> customerLines;
  final String projectLine;
  final List<QuotationLineView> lines;
  final QuotationTotalsView totals;
  final String terms;
  final String paymentInstructions;
  final String currency;
  final bool isDraft;
  final bool outdated;

  static const Map<String, String> _kindLabels = <String, String>{
    'material': 'Material',
    'labour': 'Labour',
    'machine': 'Machine time',
    'consumables': 'Consumables',
    'finishing': 'Finishing',
    'service': 'Service',
    'other': 'Other',
    'overhead': 'Overhead',
  };

  static String kindLabel(String kind) => _kindLabels[kind] ?? kind;

  static String _money(int minor, String currency) =>
      Money(minor, currency).format();

  /// Builds the document from persisted rows. [liveCustomer] / [liveProfile]
  /// / [liveProject] are used only for drafts; issued rows always prefer the
  /// frozen snapshots so later edits cannot change an issued document.
  factory QuotationDocument.fromRows({
    required QuotationRow quote,
    required List<QuoteLineRow> lines,
    CustomerRow? liveCustomer,
    WorkshopProfile? liveProfile,
    Project? liveProject,
  }) {
    final bool issued = quote.status != 'draft';
    final String currency = quote.currency;

    // Workshop block: snapshot first when issued, live otherwise.
    String workshopName = '';
    String workshopAddress = '';
    String workshopPhone = '';
    String workshopEmail = '';
    String workshopTax = '';
    String terms = quote.terms;
    String payment = '';
    if (issued && quote.workshopSnapshotJson != null) {
      final Map<String, Object?> snap =
          _decode(quote.workshopSnapshotJson!) ?? <String, Object?>{};
      workshopName = (snap['name'] as String?) ?? '';
      workshopAddress = (snap['address'] as String?) ?? '';
      workshopPhone = (snap['phone'] as String?) ?? '';
      workshopEmail = (snap['email'] as String?) ?? '';
      workshopTax = (snap['taxId'] as String?) ?? '';
      payment = (snap['paymentInstructions'] as String?) ?? '';
      final String? snapTerms = snap['quotationTerms'] as String?;
      if (terms.isEmpty && snapTerms != null) terms = snapTerms;
    } else if (liveProfile != null) {
      workshopName = liveProfile.name;
      workshopAddress = liveProfile.address ?? '';
      workshopPhone = liveProfile.phone ?? '';
      workshopEmail = liveProfile.email ?? '';
      workshopTax = liveProfile.taxId ?? '';
      payment = liveProfile.paymentInstructions;
      if (terms.isEmpty) terms = liveProfile.quotationTerms;
    }
    final List<String> workshopLines = <String>[
      if (workshopName.isNotEmpty) workshopName,
      if (workshopAddress.isNotEmpty) workshopAddress,
      if (workshopPhone.isNotEmpty) 'Tel $workshopPhone',
      if (workshopEmail.isNotEmpty) workshopEmail,
      if (workshopTax.isNotEmpty) 'Reg/Tax ID $workshopTax',
    ];

    // Customer block: snapshot first when issued.
    String customerTitle = '';
    final List<String> customerLines = <String>[];
    if (issued && quote.customerSnapshotJson != null) {
      final Map<String, Object?> snap =
          _decode(quote.customerSnapshotJson!) ?? <String, Object?>{};
      customerTitle = (snap['name'] as String?) ?? '';
      final String? business = snap['businessName'] as String?;
      final String? address = snap['address'] as String?;
      final String? phone = snap['phone'] as String?;
      final String? email = snap['email'] as String?;
      if (business != null && business.isNotEmpty) customerLines.add(business);
      if (address != null && address.isNotEmpty) customerLines.add(address);
      if (phone != null && phone.isNotEmpty) customerLines.add('Tel $phone');
      if (email != null && email.isNotEmpty) customerLines.add(email);
    } else if (liveCustomer != null) {
      customerTitle = liveCustomer.name;
      if (liveCustomer.businessName?.isNotEmpty ?? false) {
        customerLines.add(liveCustomer.businessName!);
      }
      if (liveCustomer.address?.isNotEmpty ?? false) {
        customerLines.add(liveCustomer.address!);
      }
      if (liveCustomer.phone?.isNotEmpty ?? false) {
        customerLines.add('Tel ${liveCustomer.phone}');
      }
      if (liveCustomer.email?.isNotEmpty ?? false) {
        customerLines.add(liveCustomer.email!);
      }
    }
    if (customerTitle.isEmpty) customerTitle = 'No customer selected';

    // Project reference: snapshot first when issued.
    String projectLine = '';
    if (issued && quote.projectSnapshotJson != null) {
      final Map<String, Object?> snap =
          _decode(quote.projectSnapshotJson!) ?? <String, Object?>{};
      final String name = (snap['name'] as String?) ?? '';
      final String job = (snap['jobNumber'] as String?) ?? '';
      if (name.isNotEmpty) {
        projectLine = job.isEmpty ? name : '$name · $job';
      }
    } else if (liveProject != null) {
      final String job = liveProject.jobNumber ?? '';
      projectLine = job.isEmpty
          ? liveProject.name
          : '${liveProject.name} · $job';
    }

    final List<QuotationLineView> lineViews = <QuotationLineView>[];
    int grossSum = 0;
    for (final QuoteLineRow l in lines) {
      final int lineGross =
          Money(l.unitPriceMinor, currency).scaleByMicros(l.quantityMicros).minor;
      final int lineDiscount =
          Money(lineGross, currency).percentOf(l.discountRatePpm).minor;
      final int amount = lineGross - lineDiscount;
      grossSum += amount;
      lineViews.add(QuotationLineView(
        kindLabel: kindLabel(l.kind),
        description: l.description,
        quantityText: formatQuantityMicros(l.quantityMicros),
        unit: l.unit,
        unitPriceText: _money(l.unitPriceMinor, currency),
        discountText: l.discountRatePpm == 0
            ? '—'
            : formatPpm(l.discountRatePpm),
        amountText: _money(amount, currency),
      ));
    }

    // Totals from the stored row (kept in sync by the repository on every
    // line write) — recomputing here could drift from the saved snapshot.
    final QuotationTotalsView totals = QuotationTotalsView(
      subtotalText: _money(quote.subtotalMinor, currency),
      discountText: quote.discountMinor == 0
          ? '—'
          : '−${_money(quote.discountMinor, currency)}',
      taxText: quote.taxMinor == 0
          ? '—'
          : _money(quote.taxMinor, currency),
      overheadText: quote.overheadMinor == 0
          ? '—'
          : _money(quote.overheadMinor, currency),
      totalText: _money(quote.totalMinor, currency),
      currency: currency,
      hasMarkup: quote.markupPpm > 0,
      markupText: formatPpm(quote.markupPpm),
      marginText: quote.totalMinor > 0 && quote.costMinor >= 0
          ? formatPpm(Money(quote.totalMinor - quote.costMinor, currency)
              .percentOf(1000000)
              .minor)
          : '—',
      costText: _money(quote.costMinor, currency),
    );

    final DateTime? issuedAt = quote.issuedAt;
    final String issuedDateText = issuedAt == null
        ? '—'
        : '${issuedAt.year}-${issuedAt.month.toString().padLeft(2, '0')}-'
            '${issuedAt.day.toString().padLeft(2, '0')}';

    String validityText = '—';
    if (issuedAt != null && quote.validityDays > 0) {
      final DateTime until =
          issuedAt.add(Duration(days: quote.validityDays));
      validityText =
          '${until.year}-${until.month.toString().padLeft(2, '0')}-'
              '${until.day.toString().padLeft(2, '0')}';
    }

    return QuotationDocument(
      numberLine: quote.number ?? 'Not issued yet',
      revisionText: 'Revision ${quote.revision}',
      status: quote.status,
      issuedDateText: issuedDateText,
      validityText: validityText,
      title: quote.title.isEmpty ? 'Quotation' : quote.title,
      workshopLines: workshopLines,
      customerTitle: customerTitle,
      customerLines: customerLines,
      projectLine: projectLine,
      lines: lineViews,
      totals: totals,
      terms: terms,
      paymentInstructions: payment,
      currency: currency,
      isDraft: quote.status == 'draft',
      outdated: quote.sourceOutdated,
    );
  }

  /// Issued snapshots are JSON objects written by this build; a corrupted
  /// or foreign value decodes to null and the UI falls back to "not set"
  /// rather than crashing a preview.
  static Map<String, Object?>? _decode(String json) {
    try {
      final Object? value = jsonDecode(json);
      if (value is Map<String, Object?>) return value;
      if (value is Map) {
        return <String, Object?>{
          for (final MapEntry<Object?, Object?> e in value.entries)
            if (e.key is String) e.key! as String: e.value,
        };
      }
      return null;
    } on Object {
      return null;
    }
  }
}
