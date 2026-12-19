/// m70 — Irregular / Polygonal Nesting Setup (spec §3.47, PRD Phase 08).
///
/// Extends the Phase 05 Cutting Optimizer with `CutMode.cutPolygon`:
/// real polygon pieces (never bounding-box substitution), multi stock
/// with quantities, material/thickness labels, rotation & grain,
/// kerf + spacing + trim, deterministic bounded solve off the UI
/// thread with progress / cancel / stale guards, and results drawn
/// from the actual geometry with PDF / CSV / DXF exports in plan
/// coordinates. Fabrication patterns enter through the documented
/// pattern bridge with full provenance.
///
/// Disclosures shown on screen: solver is deterministic and bounded
/// (not an optimality claim); polygon collision is boundary-distance +
/// containment based; holes are supported only when the validated
/// polygon path carries them, otherwise conservative occupancy; no
/// guillotine claim is ever made for irregular layouts.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/database/app_database.dart';
import '../../../../data/repositories/fabrication_repository.dart';
import '../../../../data/repositories/phase08_repository.dart';
import '../../../../data/repositories/quotation_repository.dart';
import '../../../fabrication/domain/pattern/pattern_dto.dart';
import '../../../workshop/export/document_exporter.dart';
import '../../application/cut_runner.dart';
import '../../application/pattern_bridge.dart';
import '../../application/stock_service.dart';
import '../../domain/cut_types.dart';
import '../../domain/polygon_ops.dart';
import '../../domain/solver_polygon.dart';
import '../../domain/csv_io.dart';
import '../../domain/cut_pdf_writer.dart';
import '../../domain/plan_dxf.dart';
import '../../domain/plan_validator.dart';
import '../widgets/solver_layout_painter.dart';

final Provider<StockService> _stockServiceProvider =
    Provider<StockService>((Ref ref) => StockService(ref.watch(appDatabaseProvider)));

class PolygonNestingScreen extends ConsumerStatefulWidget {
  const PolygonNestingScreen({super.key});

  @override
  ConsumerState<PolygonNestingScreen> createState() =>
      _PolygonNestingScreenState();
}

class _StockDraft {
  _StockDraft({
    required this.id,
    required this.label,
    required this.widthM,
    required this.heightM,
    required this.quantity,
    this.materialId = '',
    this.thicknessM = 0,
  });

  String id;
  String label;
  double widthM;
  double heightM;
  int quantity;
  String materialId;
  double thicknessM;
}

class _PolygonNestingScreenState extends ConsumerState<PolygonNestingScreen> {
  final List<_StockDraft> _stocks = <_StockDraft>[];
  final List<PieceSpec> _pieces = <PieceSpec>[];

  // constraints
  double _kerfM = 0.002;
  double _spacingM = 0.004;
  double _trimM = 0.01;
  bool _rotationAllowed = true;
  bool _grainMarked = false;

  // run state
  CutRunHandle? _handle;
  int _runId = 0;
  int _progressDone = 0;
  int _progressTotal = 0;
  CutPlanResult? _plan;
  ValidationReport? _report;
  String? _refusal;
  bool _running = false;

  Map<String, Object?>? _provenance;
  String? _tessellationDisclosed;
  double _tessellationErrorM = 0;

  final TextEditingController _nameController =
      TextEditingController(text: 'Irregular nesting');

  @override
  void initState() {
    super.initState();
    _prefillStocks();
  }

  @override
  void dispose() {
    _handle?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _prefillStocks() async {
    try {
      final List<StockItemRow> rows = await ref
          .read(_stockServiceProvider)
          .watchStock()
          .first;
      int i = 0;
      for (final StockItemRow r in rows) {
        if (r.kind != 'sheet' || r.widthM <= 0 || r.heightM <= 0) {
          continue;
        }
        if (r.quantity < 1) {
          continue;
        }
        setState(() {
          _stocks.add(_StockDraft(
            id: r.id,
            label: r.name,
            widthM: r.widthM,
            heightM: r.heightM,
            quantity: r.quantity,
            materialId: r.materialId,
          ));
        });
        i++;
        if (i >= 6) {
          break;
        }
      }
      if (_stocks.isEmpty) {
        setState(() {
          _stocks.add(_StockDraft(
            id: 'sheet-1',
            label: 'Sheet A (500 ×500 mm)',
            widthM: 0.5,
            heightM: 0.5,
            quantity: 1,
          ));
        });
      }
    } on Object {
      setState(() {
        _stocks.add(_StockDraft(
          id: 'sheet-1',
          label: 'Sheet A (500 ×500 mm)',
          widthM: 0.5,
          heightM: 0.5,
          quantity: 1,
        ));
      });
    }
  }

  // ── pieces ─────────────────────────────────────────────────────────

  Future<void> _addPieceDialog() async {
    String shape = 'rect';
    final TextEditingController id =
        TextEditingController(text: 'piece-${_pieces.length + 1}');
    final TextEditingController label =
        TextEditingController(text: 'P${_pieces.length + 1}');
    final TextEditingController a =
        TextEditingController(text: '0.12');
    final TextEditingController b =
        TextEditingController(text: '0.08');
    final TextEditingController qty = TextEditingController(text: '1');
    final TextEditingController poly = TextEditingController(
        text: '0,0; 0.1,0; 0.1,0.06; 0.05,0.1; 0,0.08');

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setD) {
          return AlertDialog(
            title: const Text('Add piece'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DropdownButtonFormField<String>(
                    initialValue: shape,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                          value: 'rect', child: Text('Rectangle')),
                      DropdownMenuItem<String>(
                          value: 'circle', child: Text('Circle / disc')),
                      DropdownMenuItem<String>(
                          value: 'polygon', child: Text('Polygon')),
                    ],
                    onChanged: (String? v) =>
                        setD(() => shape = v ?? 'rect'),
                    decoration:
                        const InputDecoration(labelText: 'Shape'),
                  ),
                  TextField(
                    controller: id,
                    decoration:
                        const InputDecoration(labelText: 'Piece id'),
                  ),
                  TextField(
                    controller: label,
                    decoration:
                        const InputDecoration(labelText: 'Label'),
                  ),
                  if (shape == 'rect') ...<Widget>[
                    TextField(
                      controller: a,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Width (m)'),
                    ),
                    TextField(
                      controller: b,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Height (m)'),
                    ),
                  ] else if (shape == 'circle') ...<Widget>[
                    TextField(
                      controller: a,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Diameter (m)'),
                    ),
                  ] else ...<Widget>[
                    TextField(
                      controller: poly,
                      maxLines: 3,
                      decoration: const InputDecoration(
                          labelText:
                              'Vertices (x,y in metres, semicolon-separated)'),
                    ),
                  ],
                  TextField(
                    controller: qty,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Quantity'),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey<String>('m70.addPieceOk'),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) {
      return;
    }
    final int q = int.tryParse(qty.text.trim()) ?? 1;
    PieceSpec? spec;
    if (shape == 'rect') {
      final double w = double.tryParse(a.text.trim()) ?? 0;
      final double h = double.tryParse(b.text.trim()) ?? 0;
      if (w > 0 && h > 0) {
        spec = PieceSpec(
          id: id.text.trim(),
          label: label.text.trim(),
          lengthM: w,
          widthM: w,
          heightM: h,
          quantity: q,
          allowRotation: _rotationAllowed,
          grainSensitive: _grainMarked,
        );
      }
    } else if (shape == 'circle') {
      final double d = double.tryParse(a.text.trim()) ?? 0;
      if (d > 0) {
        spec = _discPiece(id.text.trim(), label.text.trim(), d / 2, q);
      }
    } else {
      final List<double>? verts = _parseVerts(poly.text);
      if (verts != null && verts.length >= 6) {
        double minX = double.infinity, minY = double.infinity;
        double maxX = -double.infinity, maxY = -double.infinity;
        for (int k = 0; k + 1 < verts.length; k += 2) {
          minX = minX > verts[k] ? verts[k] : minX;
          maxX = maxX < verts[k] ? verts[k] : maxX;
          minY = minY > verts[k + 1] ? verts[k + 1] : minY;
          maxY = maxY < verts[k + 1] ? verts[k + 1] : maxY;
        }
        spec = PieceSpec(
          id: id.text.trim(),
          label: label.text.trim(),
          lengthM: 0,
          widthM: maxX - minX,
          heightM: maxY - minY,
          quantity: q,
          allowRotation: _rotationAllowed,
          grainSensitive: _grainMarked,
          polygon: verts,
        );
      }
    }
    if (spec == null) {
      _notify('Invalid piece', 'Check the dimensions or vertices.');
      return;
    }
    setState(() {
      _pieces.add(spec!);
      _plan = null;
      _refusal = null;
    });
  }

  static List<double>? _parseVerts(String raw) {
    final List<double> out = <double>[];
    for (final String part in raw.split(';')) {
      final List<String> xy = part.split(',');
      if (xy.length != 2) {
        continue;
      }
      final double? x = double.tryParse(xy[0].trim());
      final double? y = double.tryParse(xy[1].trim());
      if (x == null || y == null) {
        return null;
      }
      out.add(x);
      out.add(y);
    }
    return out.length >= 6 ? out : null;
  }

  static PieceSpec _discPiece(
      String id, String label, double r, int quantity) {
    final List<double> pts = <double>[];
    const int n = 48;
    for (int i = 0; i < n; i++) {
      final double t = 2 * math.pi * i / n;
      pts.add(r + r * math.cos(t));
      pts.add(r + r * math.sin(t));
    }
    return PieceSpec(
      id: id,
      label: label,
      lengthM: 0,
      widthM: 2 * r,
      heightM: 2 * r,
      quantity: quantity,
      allowRotation: true,
      grainSensitive: false,
      polygon: pts,
    );
  }

  // ── fabrication bridge ─────────────────────────────────────────────

  Future<void> _importFromFabrication() async {
    final FabricationRepository repo =
        DriftFabricationRepository(ref.read(appDatabaseProvider));
    final List<SavedFabricationDesign> saved = await repo.watchList().first;
    final List<PatternDesign> designs = <PatternDesign>[];
    for (final SavedFabricationDesign d in saved) {
      try {
        final Object? raw = jsonDecode(d.patternJson);
        if (raw is Map<String, Object?>) {
          designs.add(PatternDesign.fromJson(raw));
        }
      } on Object {
        // a corrupt stored payload is skipped, never guessed at
      }
    }
    final List<PatternDesign> valid = designs
        .where((PatternDesign d) =>
            d.validation.status == PatternStatus.valid &&
            d.canEnterManufacturing)
        .toList();
    if (!mounted) {
      return;
    }
    if (valid.isEmpty) {
      _notify('No valid patterns',
          'Only fully valid, developable patterns can enter nesting. '
          'Refused or non-developable designs carry no cutting geometry.');
      return;
    }
    final PatternDesign? picked =
        await showModalBottomSheet<PatternDesign>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: <Widget>[
          Text('Fabrication patterns', style: AppTypography.sectionTitle),
          Text(
            'Only valid, kerf-free patterns are listed. The bridge keeps '
            'design id, revision, material, thickness, quantity, '
            'validation and input fingerprint.',
            style: AppTypography.cardSubtitle
                ?.copyWith(color: AppColors.ink600),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final PatternDesign d in valid)
            ListTile(
              key: ValueKey<String>('m70.pattern.${d.designId}'),
              title: Text('${d.designId} · r${d.revision}'),
              subtitle: Text(
                  '${d.familyId} · qty ${d.quantity} · ${d.validation.status.name}'),
              onTap: () => Navigator.of(ctx).pop(d),
            ),
        ],
      ),
    );
    if (picked == null) {
      return;
    }
    final PatternBridgeResult result = bridgePatternToNesting(picked);
    if (!result.ok) {
      _notify('Bridge refused', result.refusal!);
      return;
    }
    setState(() {
      _pieces
        ..clear()
        ..addAll(result.pieces.map((PatternPieceDraft d) => d.spec));
      _provenance = result.provenance;
      _tessellationDisclosed = result.tessellationDisclosed;
      _tessellationErrorM = result.tessellationErrorM;
      _plan = null;
      _refusal = null;
      _grainMarked = picked.approximation.method != 'exact';
      for (int i = 0; i < _pieces.length; i++) {
        final PieceSpec s = _pieces[i];
        _pieces[i] = PieceSpec(
          id: s.id, label: s.label, lengthM: s.lengthM,
          widthM: s.widthM, heightM: s.heightM, quantity: s.quantity,
          allowRotation: s.allowRotation, grainSensitive: _grainMarked,
          materialId: s.materialId, profileType: s.profileType,
          polygon: s.polygon, holes: s.holes,
        );
      }
    });
    _notify('Pattern imported',
        '${result.pieces.length} piece(s) from ${picked.designId} r${picked.revision}. '
        'Tessellation error ≤ ${(result.tessellationErrorM * 1000).toStringAsFixed(3)} mm.');
  }

  // ── run ────────────────────────────────────────────────────────────

  CutJobInput _buildInput() {
    final List<StockSpec> stocks = <StockSpec>[
      for (final _StockDraft s in _stocks)
        StockSpec(
          id: s.id,
          label: s.label,
          kind: StockKind.sheet,
          widthM: s.widthM,
          heightM: s.heightM,
          lengthM: 0,
          quantity: s.quantity,
          materialId: s.materialId,
          profileType: '',
          unitCost: 0,
          isOffcut: false,
        ),
    ];
    return CutJobInput(
      stocks: stocks,
      pieces: List<PieceSpec>.from(_pieces),
      constraints: CutConstraints(
        kerfM: _kerfM,
        trimM: _trimM,
        minOffcutM: 0.02,
        guillotine: false,
        rotationAllowed: _rotationAllowed,
        grainMarked: _grainMarked,
        spacingM: _spacingM,
      ),
      mode: CutMode.cutPolygon,
      name: _nameController.text.trim().isEmpty
          ? 'Irregular nesting'
          : _nameController.text.trim(),
      // Provenance rides beside the payload (nesting_jobs.provenance_json),
      // not inside CutJobInput — Phase 05's input type stays untouched.
    );
  }

  Future<void> _run() async {
    if (_running) {
      return;
    }
    if (_stocks.isEmpty || _pieces.isEmpty) {
      _notify('Nothing to nest',
          'Add at least one stock sheet and one piece.');
      return;
    }
    final CutJobInput input = _buildInput();
    final List<PolygonIssue> issues = validatePolygonJob(input);
    if (issues.isNotEmpty) {
      setState(() => _refusal = issues.first.message);
      _notify('Invalid input', issues.first.message);
      return;
    }
    setState(() {
      _running = true;
      _refusal = null;
      _plan = null;
      _report = null;
      _progressDone = 0;
      _progressTotal = 0;
      _runId++;
    });
    final int myRun = _runId;
    final CutRunHandle handle =
        startCutRun(input, kPolygonStrategy);
    _handle = handle;
    handle.progress.listen((CutRunProgress p) {
      if (mounted && myRun == _runId) {
        setState(() {
          _progressDone = p.done;
          _progressTotal = p.total;
        });
      }
    });
    final CutRunOutcome outcome = await handle.done;
    if (!mounted || myRun != _runId) {
      return; // stale run — never applied
    }
    setState(() {
      _running = false;
      _handle = null;
      if (outcome.cancelled) {
        _refusal = 'Run cancelled.';
      } else if (!outcome.ok) {
        _refusal = outcome.refusal ??
            'The layout failed the independent feasibility check.';
      } else {
        _plan = outcome.plan;
        _report = outcome.report;
      }
    });
    if (_plan != null) {
      _notify('Layout complete',
          '${(_plan!.metrics.utilization * 100).toStringAsFixed(1)}% of used '
          'sheet area · ${_plan!.unplaced.length} unplaced.');
    }
  }

  void _cancelRun() {
    _handle?.cancel();
  }

  // ── persistence + quotation ────────────────────────────────────────

  Future<String?> _savePlan() async {
    final CutPlanResult? plan = _plan;
    if (plan == null) {
      return null;
    }
    try {
      final NestingRepository repo =
          NestingRepository(ref.read(appDatabaseProvider));
      final String jobId = await repo.saveJob(
        name: _nameController.text.trim().isEmpty
            ? 'Irregular nesting'
            : _nameController.text.trim(),
        inputJson: jsonEncode(_buildInput().toJson()),
        provenanceJson:
            _provenance == null ? null : encodeProvenance(_provenance!),
      );
      final String planId = await repo.appendPlan(
        jobId: jobId,
        planJson: jsonEncode(plan.toJson()),
        strategy: plan.strategy,
        complete: plan.complete,
        unplacedCount: plan.unplaced.length,
        utilization: plan.metrics.utilization,
      );
      _notify('Saved', 'Job and plan stored — reopen it from search or '
          'the library.');
      return planId;
    } on Object catch (e) {
      _notify('Save failed', e.toString());
      return null;
    }
  }

  Future<void> _sendToQuotation() async {
    final CutPlanResult? plan = _plan;
    if (plan == null) {
      return;
    }
    try {
      final String? planRowId = await _savePlan();
      final String planRef =
          planRowId ?? 'run-${DateTime.now().millisecondsSinceEpoch}';
      final QuotationRepository repo =
          ref.read(quotationRepositoryProvider);
      final List<QuotationRow> drafts =
          await repo.watchList(draftsOnly: true).first;
      final QuotationRow draft;
      if (drafts.isEmpty) {
        final String currency =
            ref.read(workshopProfileProvider).valueOrNull?.defaultCurrency ?? '';
        draft = await repo.createDraft(
            currency: currency.isEmpty ? 'USD' : currency,
            title: 'Nesting materials');
      } else {
        draft = drafts.first;
      }
      final List<QuoteLineRow> existing = await repo.linesOf(draft.id);

      final Map<String, StockSpec> specById = <String, StockSpec>{
        for (final StockSpec sp in _buildInput().stocks) sp.id: sp,
      };
      final Map<String, int> usedByStock = <String, int>{};
      for (final PiecePlacement pl in plan.placements) {
        final StockSpec? sp = specById[pl.stockSpecId];
        final String key =
            '${sp?.label ?? pl.stockSpecId} (ref ${pl.stockSpecId})';
        usedByStock[key] = (usedByStock[key] ?? 0) + 1;
      }

      final List<QuoteLineDraft> next = <QuoteLineDraft>[];
      for (final QuoteLineRow r in existing) {
        next.add(QuoteLineDraft(
          id: r.id,
          kind: r.kind,
          description: r.description,
          quantityMicros: r.quantityMicros,
          unit: r.unit,
          unitPriceMinor: r.unitPriceMinor,
          unitCostMinor: r.unitCostMinor,
          discountRatePpm: r.discountRatePpm,
          currency: r.currency,
          sourceKind: r.sourceKind,
          sourceRefId: r.sourceRefId,
          sourceRevision: r.sourceRevision,
          sortOrder: r.sortOrder,
        ));
      }
      int order = next.length;
      for (final MapEntry<String, int> e in usedByStock.entries) {
        next.add(QuoteLineDraft(
          kind: 'material',
          description: 'Stock requirement — ${e.key} · nesting plan '
              '$planRef (${e.value} sheet use(s), '
              '${plan.unplaced.length} unplaced)',
          quantityMicros: e.value * 1000000,
          unit: 'ea',
          unitPriceMinor: 0,
          currency: draft.currency,
          sourceKind: 'cut_plan',
          sourceRefId: planRef,
          sourceRevision: '${plan.solverVersion}',
          sortOrder: order++,
        ));
      }
      await repo.replaceLines(draft.id, next);
      _notify('Sent to quotation',
          '${usedByStock.length} stock requirement line(s) appended to '
          'draft "${draft.title}" — descriptions carry the plan id; '
          'nothing else in the quote was touched.');
    } on QuotationImmutableException catch (e) {
      _notify('Quotation refused', e.message);
    } on Object catch (e) {
      _notify('Quotation failed', e.toString());
    }
  }

  // ── exports ────────────────────────────────────────────────────────

  Future<void> _exportCsv() async {
    final CutPlanResult? plan = _plan;
    if (plan == null) return;
    final String csv = planToCsv(_buildInput(), plan);
    final DocumentExportOutcome o =
        await const DocumentExporter().saveText(
      text: csv,
      suggestedName: '${_slug()}.csv',
      dialogTitle: 'Export nesting CSV',
    );
    _outcome(o, 'CSV');
  }

  Future<void> _exportPdf() async {
    final CutPlanResult? plan = _plan;
    if (plan == null) return;
    final Uint8List bytes = buildCutPdf(
      _buildInput(),
      plan,
      validatedBy: 'Phase 08 irregular nesting validator',
    );
    final DocumentExportOutcome o =
        await const DocumentExporter().saveBytes(
      bytes: bytes,
      suggestedName: '${_slug()}.pdf',
      dialogTitle: 'Export nesting PDF',
    );
    _outcome(o, 'PDF');
  }

  Future<void> _exportDxf() async {
    final CutPlanResult? plan = _plan;
    if (plan == null) return;
    final String dxf = planToDxf(_buildInput(), plan);
    final DocumentExportOutcome o =
        await const DocumentExporter().saveText(
      text: dxf,
      suggestedName: '${_slug()}.dxf',
      dialogTitle: 'Export nesting DXF',
    );
    _outcome(o, 'DXF');
  }

  void _outcome(DocumentExportOutcome o, String kind) {
    _notify(
      switch (o) {
        DocumentExportOutcome.saved => '$kind exported',
        DocumentExportOutcome.cancelled => 'Export cancelled',
        DocumentExportOutcome.failed => 'Export failed',
      },
      o == DocumentExportOutcome.saved
          ? 'Plan coordinates (metres→mm where applicable) — the export '
              'never claims more than the provider confirmed.'
          : '',
    );
  }

  String _slug() {
    final String base = _nameController.text.trim().isEmpty
        ? 'nesting'
        : _nameController.text.trim();
    return base.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  }

  void _notify(String title, String body) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(body.isEmpty ? title : '$title — $body'),
    ));
  }

  // ── build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutterCompact, AppSpacing.sm, AppSpacing.lg, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('m70.back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20, color: AppColors.navy900),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Irregular Nesting',
                            style: AppTypography.pageTitle),
                        Text('Polygonal sheets · deterministic bounded solver',
                            style: AppTypography.pageSubtitle),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg,
                    AppSpacing.md, AppSpacing.lg, AppSpacing.xxl),
                children: <Widget>[
                  _card('Sheet setup', <Widget>[
                    for (int i = 0; i < _stocks.length; i++)
                      _stockRow(i),
                    TextButton.icon(
                      key: const ValueKey<String>('m70.addStock'),
                      onPressed: () => setState(() {
                        _stocks.add(_StockDraft(
                          id: 'sheet-${_stocks.length + 1}',
                          label: 'Sheet ${_stocks.length + 1}',
                          widthM: 0.5,
                          heightM: 0.5,
                          quantity: 1,
                        ));
                      }),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add stock'),
                    ),
                  ]),
                  _card('Pieces (${_pieces.length})', <Widget>[
                    for (final PieceSpec p in _pieces)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                            '${p.label} · ${p.id} ×${p.quantity}'),
                        subtitle: Text(p.hasPolygon
                            ? 'Polygon · ${p.polygon!.length ~/ 2} vertices'
                                '${p.holes != null ? ' · ${p.holes!.length} hole(s)' : ''}'
                            : '${(p.widthM * 1000).toStringAsFixed(0)} × '
                                '${(p.heightM * 1000).toStringAsFixed(0)} mm'),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() {
                            _pieces.remove(p);
                            _plan = null;
                          }),
                        ),
                      ),
                    Row(
                      children: <Widget>[
                        FilledButton.tonalIcon(
                          key: const ValueKey<String>('m70.addPiece'),
                          onPressed: _addPieceDialog,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add piece'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        OutlinedButton.icon(
                          key: const ValueKey<String>('m70.importPattern'),
                          onPressed: _importFromFabrication,
                          icon: const Icon(Icons.account_tree_outlined,
                              size: 18),
                          label: const Text('From Fabrication'),
                        ),
                      ],
                    ),
                    if (_provenance != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.statusInfoBg,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.smm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Provenance · ${_provenance!['designId']} '
                              'r${_provenance!['revision']} · '
                              '${_provenance!['validationStatus']} · '
                              'kerfApplied=${_provenance!['kerfApplied']} · '
                              'fp ${('${_provenance!['inputFingerprint']}').substring(0, 8)}…',
                              style: AppTypography.statusChip,
                            ),
                            if (_tessellationDisclosed != null)
                              Text(_tessellationDisclosed!,
                                  style: AppTypography.lightCardSubtitle),
                          ],
                        ),
                      ),
                    ],
                  ]),
                  _card('Constraints', <Widget>[
                    _numField('Kerf (mm)', _kerfM * 1000, (double v) {
                      setState(() => _kerfM = v / 1000);
                    }),
                    _numField('Spacing (mm)', _spacingM * 1000, (double v) {
                      setState(() => _spacingM = v / 1000);
                    }),
                    _numField('Trim (mm)', _trimM * 1000, (double v) {
                      setState(() => _trimM = v / 1000);
                    }),
                    SwitchListTile(
                      key: const ValueKey<String>('m70.rotation'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Rotation allowed (90° steps)'),
                      value: _rotationAllowed,
                      onChanged: (bool v) =>
                          setState(() => _rotationAllowed = v),
                    ),
                    SwitchListTile(
                      key: const ValueKey<String>('m70.grain'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Grain direction (quarter-turn only)'),
                      subtitle: const Text(
                          'Non-exact pattern imports mark pieces grain-sensitive.'),
                      value: _grainMarked,
                      onChanged: (bool v) =>
                          setState(() => _grainMarked = v),
                    ),
                    Text(
                      'Kerf is applied once, by this solver, from these '
                      'inputs. Irregular layouts make no guillotine claim. '
                      'Holes are only cut where the validated polygon path '
                      'carries them — otherwise the outline is treated as '
                      'conservative occupancy.',
                      style: AppTypography.cardSubtitle
                          ?.copyWith(color: AppColors.ink500),
                    ),
                  ]),
                  _runSection(),
                  if (_plan != null) _resultsSection(_plan!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _runSection() {
    return _card('Solve', <Widget>[
      TextField(
        key: const ValueKey<String>('m70.name'),
        controller: _nameController,
        decoration: const InputDecoration(labelText: 'Job name'),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (_running) ...<Widget>[
        LinearProgressIndicator(
          key: const ValueKey<String>('m70.progress'),
          value: _progressTotal > 0
              ? _progressDone / (_progressTotal == 0 ? 1 : _progressTotal)
              : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _progressTotal > 0
                    ? 'Placing $_progressDone / $_progressTotal pieces'
                    : 'Starting solver…',
                style: AppTypography.lightCardSubtitle,
              ),
            ),
            FilledButton(
              key: const ValueKey<String>('m70.cancel'),
              onPressed: _cancelRun,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ] else
        FilledButton(
          key: const ValueKey<String>('m70.run'),
          onPressed: _run,
          child: const Text('Run nesting'),
        ),
      if (_refusal != null) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        Container(
          key: const ValueKey<String>('m70.refusal'),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.dangerBg,
            borderRadius: BorderRadius.circular(AppSpacing.smm),
          ),
          child: Text(_refusal!,
              style: AppTypography.cardSubtitle
                  ?.copyWith(color: AppColors.danger)),
        ),
      ],
    ]);
  }

  Widget _resultsSection(CutPlanResult plan) {
    return _card('Results', <Widget>[
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: <Widget>[
          _metric('Utilization',
              '${(plan.metrics.utilization * 100).toStringAsFixed(1)}%'),
          _metric('Placed', '${plan.placements.length}'),
          _metric('Unplaced', '${plan.unplaced.length}'),
          _metric('Sheets', '${plan.metrics.usedStockCount}'),
          _metric('Waste',
              '${(plan.metrics.wasteFraction * 100).toStringAsFixed(1)}%'),
          _metric('Conservation',
              '${plan.conservationError.toStringAsFixed(5)}'),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Container(
        key: const ValueKey<String>('m70.canvas'),
        height: 260,
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppSpacing.smm),
        ),
        child: ZoomableLayout(
          child: CustomPaint(
            painter: Layout2DPainter(
              input: _buildInput(),
              plan: plan,
            ),
            size: const Size(640, 400),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (plan.unplaced.isNotEmpty)
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.statusWarningBg,
            borderRadius: BorderRadius.circular(AppSpacing.smm),
          ),
          child: Text(
            'Unplaced (${plan.unplaced.length}): '
            '${plan.unplaced.map((UnplacedPiece u) => u.pieceId).join(', ')} '
            '— honest gaps; the solver never hides a piece.',
            style: AppTypography.cardSubtitle
                ?.copyWith(color: AppColors.statusWarningFg),
          ),
        ),
      if (_tessellationDisclosed != null)
        Text('Tessellation: $_tessellationDisclosed',
            style: AppTypography.cardSubtitle
                ?.copyWith(color: AppColors.ink500)),
      Text(
        'Limitations: deterministic bounded search — not an optimality '
        'claim; polygon clearance uses boundary distance with bbox '
        'prefiltering; grain restricts rotation to quarter turns; '
        'kerf counted once in the conservation check.',
        style: AppTypography.cardSubtitle
            ?.copyWith(color: AppColors.ink500),
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        children: <Widget>[
          OutlinedButton.icon(
            key: const ValueKey<String>('m70.exportCsv'),
            onPressed: _exportCsv,
            icon: const Icon(Icons.table_chart_outlined, size: 18),
            label: const Text('CSV'),
          ),
          OutlinedButton.icon(
            key: const ValueKey<String>('m70.exportPdf'),
            onPressed: _exportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF'),
          ),
          OutlinedButton.icon(
            key: const ValueKey<String>('m70.exportDxf'),
            onPressed: _exportDxf,
            icon: const Icon(Icons.crop_free, size: 18),
            label: const Text('DXF'),
          ),
          OutlinedButton.icon(
            key: const ValueKey<String>('m70.save'),
            onPressed: _savePlan,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('Save'),
          ),
          FilledButton.icon(
            key: const ValueKey<String>('m70.quote'),
            onPressed: _sendToQuotation,
            icon: const Icon(Icons.request_quote_outlined, size: 18),
            label: const Text('To Quotation'),
          ),
        ],
      ),
    ]);
  }

  Widget _metric(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surface100,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.border),
        ),
        child: Text('$label $value',
            style: AppTypography.statusChip
                ?.copyWith(color: AppColors.navy800)),
      );

  Widget _stockRow(int i) {
    final _StockDraft s = _stocks[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: TextFormField(
              key: ValueKey<String>('m70.stockLabel.$i'),
              initialValue: s.label,
              decoration: const InputDecoration(labelText: 'Label'),
              onChanged: (String v) => s.label = v,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextFormField(
              key: ValueKey<String>('m70.stockW.$i'),
              initialValue: (s.widthM * 1000).toStringAsFixed(0),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'W mm'),
              onChanged: (String v) =>
                  s.widthM = (double.tryParse(v) ?? 0) / 1000,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextFormField(
              key: ValueKey<String>('m70.stockH.$i'),
              initialValue: (s.heightM * 1000).toStringAsFixed(0),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'H mm'),
              onChanged: (String v) =>
                  s.heightM = (double.tryParse(v) ?? 0) / 1000,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextFormField(
              key: ValueKey<String>('m70.stockQty.$i'),
              initialValue: '${s.quantity}',
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Qty'),
              onChanged: (String v) =>
                  s.quantity = int.tryParse(v) ?? 1,
            ),
          ),
          IconButton(
            key: ValueKey<String>('m70.stockRemove.$i'),
            onPressed: () => setState(() => _stocks.removeAt(i)),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _numField(String label, double value, void Function(double) on) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextFormField(
        initialValue: value.toStringAsFixed(1),
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        onChanged: (String v) {
          final double? d = double.tryParse(v.trim());
          if (d != null && d >= 0) {
            on(d);
          }
        },
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.lg),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      );
}
