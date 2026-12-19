/// m48 Cut job setup + mcut-pieces: mode, stock rows, constraints,
/// editable piece rows with stable ids, CSV import (template + preview
/// + row errors) and the Optimize hand-off.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/cut_session.dart';
import '../application/cut_setup_controller.dart';
import '../domain/cut_types.dart';
import '../domain/csv_io.dart';

class CutSetupScreen extends ConsumerStatefulWidget {
  const CutSetupScreen({super.key});

  @override
  ConsumerState<CutSetupScreen> createState() => _CutSetupScreenState();
}

class _CutSetupScreenState extends ConsumerState<CutSetupScreen> {
  bool _showCsv = false;
  final TextEditingController _csvText = TextEditingController();

  @override
  void dispose() {
    _csvText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CutSetupState state = ref.watch(cutSetupProvider);
    final CutSetupController ctl = ref.read(cutSetupProvider.notifier);
    final CutSetupValidation validation = ctl.validate();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Cut job setup'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg,
            AppSpacing.lg, AppSpacing.lg + MediaQuery.viewPaddingOf(context).bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _section(
                  'Job',
                  children: <Widget>[
                    TextFormField(
                      initialValue: state.name,
                      decoration: const InputDecoration(
                        labelText: 'Job name',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: ctl.setName,
                    ),
                    SizedBox(height: AppSpacing.smm),
                    // The two controls need independent width on phones and
                    // with enlarged text; side-by-side squeezes both labels.
                    SegmentedButton<String>(
                      direction: MediaQuery.textScalerOf(context).scale(1) > 1.25
                          ? Axis.vertical : Axis.horizontal,
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment<String>(
                            value: 'cut1d', label: Text('Layout 1D')),
                        ButtonSegment<String>(
                            value: 'cut2d', label: Text('Layout 2D')),
                      ],
                      selected: <String>{state.mode.name},
                      onSelectionChanged: (Set<String> v) =>
                          ctl.setMode(v.first == 'cut1d'
                              ? CutMode.cut1d
                              : CutMode.cut2d),
                    ),
                    SizedBox(height: AppSpacing.sm),
                    SegmentedButton<String>(
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment<String>(value: 'mm', label: Text('mm')),
                        ButtonSegment<String>(value: 'in', label: Text('in')),
                      ],
                      selected: <String>{state.units},
                      onSelectionChanged: (Set<String> v) =>
                          ctl.setUnits(v.first),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                _section(
                  state.mode == CutMode.cut1d
                      ? 'Stock (bars)'
                      : 'Stock (sheets)',
                  trailing: TextButton.icon(
                    onPressed: ctl.addStock,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add stock'),
                  ),
                  error: validation.errors['stocks'],
                  children: <Widget>[
                    for (int i = 0; i < state.stocks.length; i++)
                      _stockRow(state, ctl, validation, i),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                _section(
                  'Constraints',
                  children: <Widget>[
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: state.mode == CutMode.cut1d
                            ? 'End trim (${state.units})'
                            : 'Edge trim (${state.units})',
                        border: const OutlineInputBorder(),
                        errorText: validation.errors['trim'],
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      initialValue: state.trimText,
                      onChanged: ctl.setTrim,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: 'Kerf (${state.units})',
                        border: const OutlineInputBorder(),
                        errorText: validation.errors['kerf'],
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      initialValue: state.kerfText,
                      onChanged: ctl.setKerf,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: 'Minimum offcut (${state.units})',
                        border: const OutlineInputBorder(),
                        errorText: validation.errors['minOffcut'],
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      initialValue: state.minOffcutText,
                      onChanged: ctl.setMinOffcut,
                    ),
                    if (state.mode == CutMode.cut2d) ...<Widget>[
                      SizedBox(height: AppSpacing.smm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _toggle(
                            'Rotation allowed',
                            state.rotationAllowed,
                            ctl.setRotationAllowed,
                          ),
                          _toggle(
                            'Guillotine cuts only',
                            state.guillotine,
                            ctl.setGuillotine,
                          ),
                          _toggle(
                            'Stock has grain direction',
                            state.grainMarked,
                            ctl.setGrainMarked,
                          ),
                        ],
                      ),
                    ],
                    if (validation.errors['grain'] != null) ...<Widget>[
                      SizedBox(height: AppSpacing.xs),
                      Text(validation.errors['grain']!,
                          style: AppTypography.fieldError),
                    ],
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                _section(
                  'Pieces & quantities',
                  trailing: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: () => setState(() => _showCsv = !_showCsv),
                        icon: const Icon(Icons.upload_file, size: 16),
                        label: Text(_showCsv ? 'Hide CSV' : 'Import CSV'),
                      ),
                      TextButton.icon(
                        onPressed: ctl.addPiece,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add piece'),
                      ),
                    ],
                  ),
                  error: validation.errors['pieces'],
                  children: <Widget>[
                    if (_showCsv) _csvPanel(state, ctl),
                    for (int i = 0; i < state.pieces.length; i++)
                      _pieceRow(state, ctl, validation, i),
                  ],
                ),
                SizedBox(height: AppSpacing.xl),
                if (!validation.ok &&
                    validation.errors.values.any((String e) =>
                        e.contains('required') || e.contains('positive')))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      'Fix the highlighted fields to run the optimizer.',
                      style: AppTypography.fieldError,
                    ),
                  ),
                FilledButton(
                  onPressed: validation.ok ? () => _optimize(state, ctl) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: const Text('Optimize'),
                ),
                SizedBox(height: AppSpacing.sm),
                Text(
                  'Optimization never deducts stock — reserve, consume and '
                  'release are explicit actions on the results and stock screens.',
                  style: AppTypography.fieldLabel,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _optimize(CutSetupState state, CutSetupController ctl) {
    final CutJobInput? input = ctl.buildInput();
    if (input == null) return;
    final String? projectId =
        GoRouter.of(context).state.uri.queryParameters['project'];
    final CutSessionController session =
        ref.read(cutSessionProvider.notifier);
    session.attachInput(input);
    session.setProject(projectId);
    context.push(AppRoutes.toolCuttingRun);
  }

  Widget _section(
    String title, {
    required List<Widget> children,
    Widget? trailing,
    String? error,
  }) {
    return Card(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(title, style: AppTypography.sectionTitle),
            if (trailing != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              trailing,
            ],
            SizedBox(height: AppSpacing.sm),
            ...children,
            if (error != null) ...<Widget>[
              SizedBox(height: AppSpacing.xs),
              Text(error, style: AppTypography.fieldError),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: AppTypography.fieldLabel),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _entryField({
    required Key key,
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
    String? error,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextFormField(
        key: key,
        initialValue: value,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.next,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          errorText: error,
        ),
      ),
    );
  }

  Widget _stockRow(CutSetupState state, CutSetupController ctl,
      CutSetupValidation validation, int i) {
    final StockRow r = state.stocks[i];
    final bool is1d = state.mode == CutMode.cut1d;
    return Container(
      key: ValueKey<String>('stock-${r.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Row(children: <Widget>[
          Expanded(child: Text('Stock ${i + 1}', style: AppTypography.lightCardTitle)),
          IconButton(tooltip: 'Remove stock row',
              onPressed: () => ctl.removeStock(r.id),
              icon: const Icon(Icons.close)),
        ]),
        _entryField(key: ValueKey<String>('stock-${r.id}-name'),
          label: 'Name', value: r.label, error: validation.errors['stock-$i-label'],
          onChanged: (String v) => ctl.updateStock(r.id, (StockRow s) => s.copyWith(label: v))),
        _entryField(key: ValueKey<String>('stock-${r.id}-length'),
          label: '${is1d ? 'Length' : 'Width'} (${state.units})', value: r.lengthText,
          error: validation.errors['stock-$i-len'] ?? validation.errors['stock-$i-dim'],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (String v) => ctl.updateStock(r.id, (StockRow s) => s.copyWith(lengthText: v))),
        if (!is1d)
          _entryField(key: ValueKey<String>('stock-${r.id}-width'),
            label: 'Height (${state.units})', value: r.widthText,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (String v) => ctl.updateStock(r.id, (StockRow s) => s.copyWith(widthText: v))),
        _entryField(key: ValueKey<String>('stock-${r.id}-quantity'),
          label: 'Quantity', value: r.quantityText, error: validation.errors['stock-$i-qty'],
          keyboardType: TextInputType.number,
          onChanged: (String v) => ctl.updateStock(r.id, (StockRow s) => s.copyWith(quantityText: v))),
      ]),
    );
  }

  Widget _pieceRow(CutSetupState state, CutSetupController ctl,
      CutSetupValidation validation, int i) {
    final PieceRow r = state.pieces[i];
    final bool is1d = state.mode == CutMode.cut1d;
    return Container(
      key: ValueKey<String>('piece-${r.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Row(children: <Widget>[
          Expanded(child: Text('Piece ${i + 1}', style: AppTypography.lightCardTitle)),
          IconButton(tooltip: 'Remove piece', onPressed: () => ctl.removePiece(r.id),
              icon: const Icon(Icons.close)),
        ]),
        _entryField(key: ValueKey<String>('piece-${r.id}-name'),
          label: 'Name', value: r.label, error: validation.errors['piece-$i-label'],
          onChanged: (String v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(label: v))),
        if (is1d)
          _entryField(key: ValueKey<String>('piece-${r.id}-length'),
            label: 'Length (${state.units})', value: r.lengthText,
            error: validation.errors['piece-$i-len'],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (String v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(lengthText: v)))
        else ...<Widget>[
          _entryField(key: ValueKey<String>('piece-${r.id}-width'),
            label: 'Width (${state.units})', value: r.widthText,
            error: validation.errors['piece-$i-dim'],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (String v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(widthText: v))),
          _entryField(key: ValueKey<String>('piece-${r.id}-height'),
            label: 'Height (${state.units})', value: r.heightText,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (String v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(heightText: v))),
        ],
        _entryField(key: ValueKey<String>('piece-${r.id}-quantity'),
          label: 'Quantity', value: r.quantityText, error: validation.errors['piece-$i-qty'],
          keyboardType: TextInputType.number,
          onChanged: (String v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(quantityText: v))),
        if (!is1d) ...<Widget>[
          SwitchListTile(contentPadding: EdgeInsets.zero,
            title: const Text('Allow rotation'), value: r.allowRotation,
            onChanged: (bool v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(allowRotation: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero,
            title: const Text('Grain sensitive'), value: r.grainSensitive,
            onChanged: (bool v) => ctl.updatePiece(r.id, (PieceRow p) => p.copyWith(grainSensitive: v))),
        ],
      ]),
    );
  }

  Widget _csvPanel(CutSetupState state, CutSetupController ctl) {
    final String template = piecesCsvTemplate(state.mode);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('CSV import — documented template', style: AppTypography.lightCardTitle),
          SizedBox(height: AppSpacing.xs),
          Text(
            'Header must be exactly: ${template.trim()} '
            '(units: ${state.units}; columns may appear in any order; '
            'optional: material${state.mode == CutMode.cut2d ? ', rotation, grain' : ''}). '
            'Errors show the line number — nothing is dropped silently.',
            style: AppTypography.fieldLabel,
          ),
          SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _csvText,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'label,length,quantity\nRiser,600,4',
            ),
            onFieldSubmitted: ctl.importCsv,
          ),
          SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              OutlinedButton(
                onPressed: () {
                  // A multiline field does not reliably submit on Enter.
                  // Preview the text currently visible in the editor.
                  ctl.importCsv(_csvText.text);
                },
                child: const Text('Preview'),
              ),
              FilledButton(
                onPressed: state.csvErrors.isEmpty &&
                        state.csvPreview.isNotEmpty
                    ? ctl.applyCsvPreview
                    : null,
                child: Text(
                    'Apply ${state.csvPreview.length} rows (replaces list)'),
              ),
            ],
          ),
          if (state.csvErrors.isNotEmpty) ...<Widget>[
            SizedBox(height: AppSpacing.sm),
            for (final CsvRowError e in state.csvErrors.take(8))
              Text('Line ${e.line}: ${e.message}',
                  style: AppTypography.fieldError),
          ] else if (state.csvPreview.isNotEmpty) ...<Widget>[
            SizedBox(height: AppSpacing.sm),
            Text('Preview (${state.csvPreview.length} rows):',
                style: AppTypography.fieldLabel),
            for (final PieceCsvRow r in state.csvPreview.take(8))
              Text(
                '  ${r.label} ×${r.quantity} — '
                '${state.mode == CutMode.cut1d ? 'L=${r.lengthM} m' : '${r.widthM}×${r.heightM} m'}',
                style: AppTypography.fieldValue,
              ),
          ],
        ],
      ),
    );
  }
}
