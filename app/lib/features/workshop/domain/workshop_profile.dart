/// Workshop identity profile + document numbering (Phase 06).
///
/// Everything here is **user-entered**. The app never invents a business
/// name, address, registration number or country tax identity, and nothing
/// in this file implies tax compliance — a quotation prints what the user
/// typed, exactly as typed.
library;

import 'package:flutter/foundation.dart';

/// Which numbered document sequence a record belongs to.
enum DocumentKind { quotation, invoice, receipt }

@immutable
class WorkshopProfile {
  const WorkshopProfile({
    this.name = '',
    this.logoPath,
    this.address,
    this.phone,
    this.email,
    this.taxId,
    this.defaultCurrency = '',
    this.quotationTerms = '',
    this.validityDays = 30,
    this.paymentInstructions = '',
    this.quotePrefix = 'Q',
    this.invoicePrefix = 'INV',
    this.receiptPrefix = 'RC',
    this.quoteSeq = 0,
    this.invoiceSeq = 0,
    this.receiptSeq = 0,
  });

  final String name;
  final String? logoPath;
  final String? address;
  final String? phone;
  final String? email;
  final String? taxId;
  final String defaultCurrency;
  final String quotationTerms;
  final int validityDays;
  final String paymentInstructions;
  final String quotePrefix;
  final String invoicePrefix;
  final String receiptPrefix;
  final int quoteSeq;
  final int invoiceSeq;
  final int receiptSeq;

  /// True when at least one identity field carries content — used by the
  /// builder/preview to say "workshop details not set" instead of printing
  /// empty lines as if they were details.
  bool get hasIdentity =>
      name.trim().isNotEmpty ||
      (address?.trim().isNotEmpty ?? false) ||
      (phone?.trim().isNotEmpty ?? false) ||
      (email?.trim().isNotEmpty ?? false) ||
      (taxId?.trim().isNotEmpty ?? false);

  int seqFor(DocumentKind kind) => switch (kind) {
        DocumentKind.quotation => quoteSeq,
        DocumentKind.invoice => invoiceSeq,
        DocumentKind.receipt => receiptSeq,
      };

  String prefixFor(DocumentKind kind) => switch (kind) {
        DocumentKind.quotation => quotePrefix,
        DocumentKind.invoice => invoicePrefix,
        DocumentKind.receipt => receiptPrefix,
      };

  /// The next number for [kind] as it would be issued: `Q-0001`, `INV-0042`.
  /// Pure — the repository advances the stored sequence inside the same
  /// transaction that saves the record, so two screens cannot claim one
  /// number.
  static String formatNumber(String prefix, int nextSeq) {
    final String cleanPrefix = prefix.trim().isEmpty ? 'DOC' : prefix.trim();
    final String digits = nextSeq.toString().padLeft(4, '0');
    return '$cleanPrefix-$digits';
  }

  String nextNumberFor(DocumentKind kind) =>
      formatNumber(prefixFor(kind), seqFor(kind) + 1);

  WorkshopProfile copyWith({
    String? name,
    String? logoPath,
    bool clearLogo = false,
    String? address,
    String? phone,
    String? email,
    String? taxId,
    String? defaultCurrency,
    String? quotationTerms,
    int? validityDays,
    String? paymentInstructions,
    String? quotePrefix,
    String? invoicePrefix,
    String? receiptPrefix,
    int? quoteSeq,
    int? invoiceSeq,
    int? receiptSeq,
  }) {
    return WorkshopProfile(
      name: name ?? this.name,
      logoPath: clearLogo ? null : (logoPath ?? this.logoPath),
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      taxId: taxId ?? this.taxId,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      quotationTerms: quotationTerms ?? this.quotationTerms,
      validityDays: validityDays ?? this.validityDays,
      paymentInstructions: paymentInstructions ?? this.paymentInstructions,
      quotePrefix: quotePrefix ?? this.quotePrefix,
      invoicePrefix: invoicePrefix ?? this.invoicePrefix,
      receiptPrefix: receiptPrefix ?? this.receiptPrefix,
      quoteSeq: quoteSeq ?? this.quoteSeq,
      invoiceSeq: invoiceSeq ?? this.invoiceSeq,
      receiptSeq: receiptSeq ?? this.receiptSeq,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WorkshopProfile &&
      other.name == name &&
      other.logoPath == logoPath &&
      other.address == address &&
      other.phone == phone &&
      other.email == email &&
      other.taxId == taxId &&
      other.defaultCurrency == defaultCurrency &&
      other.quotationTerms == quotationTerms &&
      other.validityDays == validityDays &&
      other.paymentInstructions == paymentInstructions &&
      other.quotePrefix == quotePrefix &&
      other.invoicePrefix == invoicePrefix &&
      other.receiptPrefix == receiptPrefix &&
      other.quoteSeq == quoteSeq &&
      other.invoiceSeq == invoiceSeq &&
      other.receiptSeq == receiptSeq;

  @override
  int get hashCode => Object.hash(
        name,
        logoPath,
        address,
        phone,
        email,
        taxId,
        defaultCurrency,
        quotationTerms,
        validityDays,
        paymentInstructions,
        quotePrefix,
        invoicePrefix,
        receiptPrefix,
        quoteSeq,
        invoiceSeq,
        receiptSeq,
      );
}
