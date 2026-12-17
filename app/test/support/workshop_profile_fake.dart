import 'dart:async';

import 'package:mwp_workshop/features/workshop/domain/workshop_profile.dart';

/// Stateful workshop-profile portion of settings fakes used by tests and
/// preview tools. Saving profile fields cannot rewind issued sequences.
mixin WorkshopProfileFake {
  WorkshopProfile _profile = const WorkshopProfile();
  final StreamController<WorkshopProfile> _profileChanges =
      StreamController<WorkshopProfile>.broadcast(sync: true);

  Stream<WorkshopProfile> watchWorkshopProfile() => Stream<WorkshopProfile>.multi((controller) {
    final subscription = _profileChanges.stream.listen(controller.add, onError: controller.addError);
    controller.onCancel = subscription.cancel;
    controller.add(_profile);
  });

  Future<void> saveWorkshopProfile(WorkshopProfile profile) async {
    _profile = WorkshopProfile(
      name: profile.name,
      logoPath: profile.logoPath,
      address: profile.address,
      phone: profile.phone,
      email: profile.email,
      taxId: profile.taxId,
      defaultCurrency: profile.defaultCurrency,
      quotationTerms: profile.quotationTerms,
      validityDays: profile.validityDays,
      paymentInstructions: profile.paymentInstructions,
      quotePrefix: profile.quotePrefix,
      invoicePrefix: profile.invoicePrefix,
      receiptPrefix: profile.receiptPrefix,
      quoteSeq: _profile.quoteSeq,
      invoiceSeq: _profile.invoiceSeq,
      receiptSeq: _profile.receiptSeq,
    );
    _profileChanges.add(_profile);
  }

  Future<String> issueDocumentNumber(DocumentKind kind) async {
    final int next = _profile.seqFor(kind) + 1;
    final String number = WorkshopProfile.formatNumber(_profile.prefixFor(kind), next);
    _profile = switch (kind) {
      DocumentKind.quotation => _profile.copyWith(quoteSeq: next),
      DocumentKind.invoice => _profile.copyWith(invoiceSeq: next),
      DocumentKind.receipt => _profile.copyWith(receiptSeq: next),
    };
    _profileChanges.add(_profile);
    return number;
  }
}
