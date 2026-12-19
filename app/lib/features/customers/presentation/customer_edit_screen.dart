/// mcustomer-edit — create / edit a local customer record. Name is the only
/// required field; business, contact, email, address and notes are optional.
/// "All optional except name" is enforced here, not by the database.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';

class CustomerEditScreen extends ConsumerStatefulWidget {
  const CustomerEditScreen({this.customerId, super.key});

  /// Null = create.
  final String? customerId;

  @override
  ConsumerState<CustomerEditScreen> createState() => _CustomerEditScreenState();
}

class _CustomerEditScreenState extends ConsumerState<CustomerEditScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _business = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  CustomerRow? _loaded;
  bool _missing = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.customerId != null) {
      _load();
    }
  }

  Future<void> _load() async {
    final List<CustomerRow> rows = await ref
        .read(customerRepositoryProvider)
        .watchList(search: '', includeArchived: true)
        .first;
    final CustomerRow? found = rows
        .where((CustomerRow r) => r.id == widget.customerId)
        .firstOrNull;
    if (!mounted) return;
    if (found == null) {
      setState(() => _missing = true);
      return;
    }
    _name.text = found.name;
    _business.text = found.businessName ?? '';
    _phone.text = found.phone ?? '';
    _email.text = found.email ?? '';
    _address.text = found.address ?? '';
    _notes.text = found.notes;
    setState(() => _loaded = found);
  }

  @override
  void dispose() {
    _name.dispose();
    _business.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Name is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_loaded == null) {
        await ref.read(customerRepositoryProvider).create(
              name: name,
              businessName: _business.text,
              phone: _phone.text,
              email: _email.text,
              address: _address.text,
              notes: _notes.text,
            );
      } else {
        await ref.read(customerRepositoryProvider).update(
              _loaded!.id,
              name: name,
              businessName: _business.text,
              phone: _phone.text,
              email: _email.text,
              address: _address.text,
              notes: _notes.text,
            );
      }
      if (mounted) context.pop();
    } on Object catch (e) {
      setState(() {
        _saving = false;
        _error = 'The customer could not be saved. ${e is Exception ? '' : ''}'
            'Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_missing) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Customer'),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy900,
          elevation: 0.5,
        ),
        body: Center(
          child: Text('This customer no longer exists.',
              style: AppTypography.emptyBody),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(widget.customerId == null ? 'Add customer' : 'Edit customer'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: <Widget>[
          _field(_name, 'Name *', 'Required', error: _error),
          const SizedBox(height: AppSpacing.md),
          _field(_business, 'Business', 'Optional company or shop name'),
          const SizedBox(height: AppSpacing.md),
          _field(_phone, 'Contact', 'Phone number', phone: true),
          const SizedBox(height: AppSpacing.md),
          _field(_email, 'Email', 'Optional', email: true),
          const SizedBox(height: AppSpacing.md),
          _field(_address, 'Address', 'Optional'),
          const SizedBox(height: AppSpacing.md),
          _field(_notes, 'Notes', 'Optional — terms, contacts, context',
              maxLines: 4),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue600,
              minimumSize: const Size.fromHeight(AppSpacing.onboardingActionHeight),
            ),
            child: Text(_saving ? 'Saving…' : 'Save customer'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Stored on this device only. Nothing is uploaded and contacts are '
            'never scraped from your phone.',
            style: AppTypography.lightCardSubtitle,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    String? error,
    int maxLines = 1,
    bool phone = false,
    bool email = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: phone
              ? TextInputType.phone
              : email
                  ? TextInputType.emailAddress
                  : TextInputType.text,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTypography.searchHint,
            filled: true,
            fillColor: AppColors.white,
            isDense: true,
            errorText: label.startsWith('Name') ? error : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.search),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
      ],
    );
  }
}
