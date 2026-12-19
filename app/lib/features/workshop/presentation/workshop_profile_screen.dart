/// Workshop profile (Settings → Workshop): identity, contact, quotation
/// defaults and document numbering. Everything is user-entered — the app
/// never invents a business name, address, registration number or country
/// tax identity, and prefix/sequence fields say plainly that numbers only
/// move forward when a document is issued.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../features/workshop/domain/workshop_profile.dart';

class WorkshopProfileScreen extends ConsumerStatefulWidget {
  const WorkshopProfileScreen({super.key});

  @override
  ConsumerState<WorkshopProfileScreen> createState() =>
      _WorkshopProfileScreenState();
}

class _WorkshopProfileScreenState extends ConsumerState<WorkshopProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _taxId;
  late final TextEditingController _currency;
  late final TextEditingController _terms;
  late final TextEditingController _validity;
  late final TextEditingController _payment;
  late final TextEditingController _quotePrefix;
  late final TextEditingController _invoicePrefix;
  late final TextEditingController _receiptPrefix;

  WorkshopProfile? _snapshot;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _address = TextEditingController();
    _phone = TextEditingController();
    _email = TextEditingController();
    _taxId = TextEditingController();
    _currency = TextEditingController();
    _terms = TextEditingController();
    _validity = TextEditingController();
    _payment = TextEditingController();
    _quotePrefix = TextEditingController();
    _invoicePrefix = TextEditingController();
    _receiptPrefix = TextEditingController();
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _name, _address, _phone, _email, _taxId, _currency, _terms,
      _validity, _payment, _quotePrefix, _invoicePrefix, _receiptPrefix,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(WorkshopProfile p) {
    _name.text = p.name;
    _address.text = p.address ?? '';
    _phone.text = p.phone ?? '';
    _email.text = p.email ?? '';
    _taxId.text = p.taxId ?? '';
    _currency.text = p.defaultCurrency;
    _terms.text = p.quotationTerms;
    _validity.text = p.validityDays.toString();
    _payment.text = p.paymentInstructions;
    _quotePrefix.text = p.quotePrefix;
    _invoicePrefix.text = p.invoicePrefix;
    _receiptPrefix.text = p.receiptPrefix;
  }

  Future<void> _save(WorkshopProfile current) async {
    final int validity = int.tryParse(_validity.text.trim()) ?? 30;
    final WorkshopProfile next = current.copyWith(
      name: _name.text.trim(),
      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      email: _email.text.trim().isEmpty ? null : _email.text.trim(),
      taxId: _taxId.text.trim().isEmpty ? null : _taxId.text.trim(),
      defaultCurrency: _currency.text.trim().toUpperCase(),
      quotationTerms: _terms.text,
      validityDays: validity < 0 ? 0 : validity,
      paymentInstructions: _payment.text,
      quotePrefix: _quotePrefix.text.trim().isEmpty
          ? 'Q'
          : _quotePrefix.text.trim(),
      invoicePrefix: _invoicePrefix.text.trim().isEmpty
          ? 'INV'
          : _invoicePrefix.text.trim(),
      receiptPrefix: _receiptPrefix.text.trim().isEmpty
          ? 'RC'
          : _receiptPrefix.text.trim(),
    );
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).saveWorkshopProfile(next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Workshop profile saved.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The profile could not be saved. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<WorkshopProfile> snap =
        ref.watch(workshopProfileProvider);
    final WorkshopProfile profile = snap.valueOrNull ?? const WorkshopProfile();
    if (_snapshot == null && (snap.valueOrNull != null)) {
      _snapshot = profile;
      _fill(profile);
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Workshop profile'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : () => _save(profile),
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
      body: (snap.valueOrNull == null)
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: <Widget>[
                _section('Identity'),
                _field(_name, 'Workshop name', 'Shown on quotations'),
                _field(_address, 'Address', 'Optional'),
                _field(_phone, 'Phone', 'Optional'),
                _field(_email, 'Email', 'Optional'),
                _field(_taxId, 'Registration / tax ID', 'Optional — as you enter it',
                    helper:
                        'Printed verbatim. The app makes no claim about what '
                            'it means in any jurisdiction.'),
                const SizedBox(height: AppSpacing.lg),
                _section('Quotation defaults'),
                _field(_currency, 'Default currency', 'ISO code — e.g. USD, EUR, PKR',
                    helper:
                        'Leave empty to choose per quotation. Never assumed '
                            'from your location.'),
                _field(_validity, 'Validity (days)', '30',
                    numeric: true),
                _field(_terms, 'Terms', 'Printed on every quotation', maxLines: 3),
                _field(_payment, 'Payment instructions', 'Optional', maxLines: 3),
                const SizedBox(height: AppSpacing.lg),
                _section('Document numbering'),
                _field(_quotePrefix, 'Quotation prefix', 'Q'),
                _field(_invoicePrefix, 'Invoice prefix', 'INV'),
                _field(_receiptPrefix, 'Receipt prefix', 'RC'),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    (snap.valueOrNull != null)
                        ? 'Next numbers: ${profile.nextNumberFor(DocumentKind.quotation)} · '
                            '${profile.nextNumberFor(DocumentKind.invoice)} · '
                            '${profile.nextNumberFor(DocumentKind.receipt)}. '
                            'A sequence only advances when a document is '
                            'issued or recorded — profile edits never rewind it.'
                        : '',
                    style: AppTypography.lightCardSubtitle,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _saving ? null : () => _save(profile),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    minimumSize:
                        const Size.fromHeight(AppSpacing.onboardingActionHeight),
                  ),
                  child: Text(_saving ? 'Saving…' : 'Save profile'),
                ),
              ],
            ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(title, style: AppTypography.fieldSectionLabel),
      );

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    int maxLines = 1,
    bool numeric = false,
    String? helper,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTypography.fieldLabel),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: numeric ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppTypography.searchHint,
              helperText: helper,
              helperMaxLines: 2,
              filled: true,
              fillColor: AppColors.white,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.search),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
