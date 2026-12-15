/// Compare up to three shipped grades side by side.
///
/// The table renders only what the records declare: a property one grade
/// does not carry shows `—`, never a borrowed number from another grade
/// and never a generated one. Values come from [MaterialProperty.display],
/// so every cell keeps its own basis — a minimum never masquerades as a
/// typical value across columns.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/materials/material_library.dart';

class MaterialCompareScreen extends StatefulWidget {
  const MaterialCompareScreen({this.initialFocus, super.key});

  /// Material id preselected when arriving from a record's Compare action.
  final String? initialFocus;

  @override
  State<MaterialCompareScreen> createState() => _MaterialCompareScreenState();
}

class _MaterialCompareScreenState extends State<MaterialCompareScreen> {
  static const int _maxCompare = 3;

  late final List<String> _selected;

  @override
  void initState() {
    super.initState();
    final String? focus = widget.initialFocus;
    _selected = <String>[
      if (focus != null && materialById(focus) != null) focus,
    ];
  }

  void _toggle(MaterialRecord record) {
    setState(() {
      if (_selected.contains(record.id)) {
        _selected.remove(record.id);
        return;
      }
      if (_selected.length >= _maxCompare) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Compare up to $_maxCompare grades at a time — remove '
              'one first.',
            ),
          ),
        );
        return;
      }
      _selected.add(record.id);
    });
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.toolMaterials);
    }
  }

  /// Union of the selected records' property keys, in declaration order:
  /// first the leading record's order, then any key only the others have.
  List<String> _propertyKeys(List<MaterialRecord> records) {
    final List<String> keys = <String>[];
    for (final MaterialRecord record in records) {
      for (final MaterialProperty property in record.properties) {
        if (!keys.contains(property.key)) keys.add(property.key);
      }
    }
    return keys;
  }

  @override
  Widget build(BuildContext context) {
    final List<MaterialRecord> records = <MaterialRecord>[
      for (final String id in _selected) materialById(id)!,
    ];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('compare-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Compare grades', style: AppTypography.sectionTitle),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: <Widget>[
                Text(
                  'Pick two or three grades. Each cell shows the figure '
                  'exactly as its own record states it — basis, range '
                  'endpoints and all.',
                  style: AppTypography.pageSubtitle,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final MaterialRecord record in kMaterialLibrary)
                      _ComparePill(
                        record: record,
                        selected: _selected.contains(record.id),
                        onTap: () => _toggle(record),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (records.length < 2)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: <Widget>[
                        const Icon(
                          Icons.compare_arrows_rounded,
                          size: 38,
                          color: AppColors.ink400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Select at least two grades',
                          style: AppTypography.emptyTitle,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'The table fills in as you pick — a property a '
                          'grade does not declare stays empty rather than '
                          'borrowed.',
                          style: AppTypography.emptyBody,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  _ComparisonTable(records: records),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ComparisonTable extends StatelessWidget {
  const _ComparisonTable({required this.records});

  final List<MaterialRecord> records;

  @override
  Widget build(BuildContext context) {
    final List<String> keys = _propertyKeysOf(records);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          // Enough width that every column reads at 320dp when scrolled;
          // the label column stays fixed, columns share the rest.
          constraints: BoxConstraints(
            minWidth: 140 + records.length * 130,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // ── Header: designation + condition ───────────────────────
              _Row(
                cells: <_Cell>[
                  _Cell('Grade', bold: true),
                  for (final MaterialRecord record in records)
                    _Cell(
                      '${record.designation}\n${record.condition}',
                      bold: true,
                    ),
                ],
              ),
              const _Divider(),
              // ── Identity rows ─────────────────────────────────────────
              _Row(
                cells: <_Cell>[
                  _Cell('Family'),
                  for (final MaterialRecord record in records)
                    _Cell(record.family),
                ],
              ),
              const _Divider(),
              // ── Property rows ─────────────────────────────────────────
              for (final String key in keys) ...<Widget>[
                _Row(
                  cells: <_Cell>[
                    _Cell(_labelFor(records, key)),
                    for (final MaterialRecord record in records)
                      _Cell(
                        record.property(key)?.display ?? '—',
                        muted: record.property(key) == null,
                      ),
                  ],
                ),
                const _Divider(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static List<String> _propertyKeysOf(List<MaterialRecord> records) {
    final List<String> keys = <String>[];
    for (final MaterialRecord record in records) {
      for (final MaterialProperty property in record.properties) {
        if (!keys.contains(property.key)) keys.add(property.key);
      }
    }
    return keys;
  }

  static String _labelFor(List<MaterialRecord> records, String key) {
    for (final MaterialRecord record in records) {
      final MaterialProperty? property = record.property(key);
      if (property != null) return property.label;
    }
    return key;
  }
}

class _Cell {
  const _Cell(this.text, {this.bold = false, this.muted = false});

  final String text;
  final bool bold;
  final bool muted;
}

class _Row extends StatelessWidget {
  const _Row({required this.cells});

  final List<_Cell> cells;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < cells.length; i++)
            Expanded(
              flex: i == 0 ? 3 : 4,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Text(
                  cells[i].text,
                  style: cells[i].bold
                      ? AppTypography.detailLabel
                      : cells[i].muted
                          ? AppTypography.detailValue
                              .copyWith(color: AppColors.ink400)
                          : AppTypography.detailValue,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, color: AppColors.border);
  }
}

class _ComparePill extends StatelessWidget {
  const _ComparePill({
    required this.record,
    required this.selected,
    required this.onTap,
  });

  final MaterialRecord record;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: record.designation,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.optionChipPadH,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.blue600 : AppColors.white,
            borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
            border: Border.all(
              color: selected ? AppColors.blue600 : AppColors.border,
            ),
          ),
          child: Text(
            record.designation,
            style: AppTypography.segment.copyWith(
              color: selected ? AppColors.white : AppColors.ink700,
            ),
          ),
        ),
      ),
    );
  }
}
