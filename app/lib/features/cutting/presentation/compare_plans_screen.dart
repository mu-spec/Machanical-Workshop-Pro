/// m52 — Compare plans: run two strategies on the current setup and
/// compare them side by side (Used / Waste / Unplaced / Offcuts) with a
/// Choose plan action. Infeasible candidates list their missing pieces
/// and constraints — an incomplete plan is never marked complete.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/cut_runner.dart';
import '../application/cut_setup_controller.dart' show strategiesForMode;
import '../application/cut_session.dart';
import '../domain/cut_types.dart';

class _Candidate {
  const _Candidate(this.strategy, this.outcome);
  final String strategy;
  final CutRunOutcome outcome;
}

class ComparePlansScreen extends ConsumerStatefulWidget {
  const ComparePlansScreen({super.key});

  @override
  ConsumerState<ComparePlansScreen> createState() =>
      _ComparePlansScreenState();
}

class _ComparePlansScreenState extends ConsumerState<ComparePlansScreen> {
  String? _a;
  String? _b;
  bool _running = false;
  _Candidate? _candA;
  _Candidate? _candB;

  @override
  Widget build(BuildContext context) {
    final CutSessionState session = ref.watch(cutSessionProvider);
    final CutJobInput? input = session.input;
    final List<String> strategies =
        input == null ? const <String>[] : strategiesForMode(input.mode);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Compare plans'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
      ),
      body: input == null
          ? Center(
              child: Text('Set up and optimize a job first.',
                  style: AppTypography.emptyBody),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text('Compare plans', style: AppTypography.pageTitle),
                      Text(
                        'Two strategies, same job — pick the better result.',
                        style: AppTypography.pageSubtitle,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _picker('Candidate A', strategies, _a,
                                (String? v) => setState(() => _a = v)),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _picker('Candidate B', strategies, _b,
                                (String? v) => setState(() => _b = v)),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FilledButton.icon(
                        onPressed: _running ||
                                _a == null ||
                                _b == null ||
                                _a == _b
                            ? null
                            : _runBoth,
                        icon: const Icon(Icons.play_arrow, size: 18),
                        label: Text(_running
                            ? 'Running both…'
                            : 'Run both strategies'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.blue600,
                          padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md),
                        ),
                      ),
                      if (_running) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        const Center(child: CircularProgressIndicator()),
                      ],
                      if (_candA != null && _candB != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: <Widget>[
                            Expanded(child: _candidateCard(_candA!, input)),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: _candidateCard(_candB!, input)),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (_chooseable(_candA!) && _chooseable(_candB!))
                          Text(
                            'Both candidates are feasible — choose the one '
                            'with the better Used/Waste balance for this job. '
                            'No optimality claim is made for either.',
                            style: AppTypography.fieldLabel,
                            textAlign: TextAlign.center,
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  bool _chooseable(_Candidate c) =>
      c.outcome.ok &&
      c.outcome.plan != null &&
      c.outcome.plan!.complete;

  Widget _picker(
    String label,
    List<String> options,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: value,
          hint: const Text('Strategy'),
          onChanged: onChanged,
          items: <DropdownMenuItem<String>>[
            for (final String s in options)
              DropdownMenuItem<String>(value: s, child: Text(s)),
          ],
        ),
      ),
    );
  }

  Widget _candidateCard(_Candidate c, CutJobInput input) {
    final CutRunOutcome o = c.outcome;
    if (o.refusal != null && o.plan == null) {
      return Card(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.dangerLine),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(c.strategy, style: AppTypography.lightCardTitle),
              const SizedBox(height: AppSpacing.xs),
              Text('No feasible layout', style: AppTypography.statusChip
                  .copyWith(color: AppColors.danger)),
              const SizedBox(height: AppSpacing.sm),
              Text(o.refusal!, style: AppTypography.fieldLabel),
              const SizedBox(height: AppSpacing.sm),
              Text('Pieces that could not be placed:',
                  style: AppTypography.fieldLabel),
              for (final PieceSpec p in input.pieces)
                Text('· ${p.label} ×${p.quantity}',
                    style: AppTypography.fieldValue),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Constraints in force: trim ${input.constraints.trimM} m, '
                'kerf ${input.constraints.kerfM} m, min offcut '
                '${input.constraints.minOffcutM} m.',
                style: AppTypography.fieldLabel,
              ),
            ],
          ),
        ),
      );
    }
    final CutPlanResult plan = o.plan!;
    final PlanMetrics m = plan.metrics;
    return Card(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(c.strategy, style: AppTypography.lightCardTitle)),
                Text(
                  plan.complete ? 'complete' : 'incomplete',
                  style: AppTypography.statusChip.copyWith(
                    color: plan.complete
                        ? AppColors.statusSuccessFg
                        : AppColors.statusWarningFg,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _metric('Used', '${(m.utilization * 100).toStringAsFixed(1)}%'),
            _metric('Waste', '${(m.wasteFraction * 100).toStringAsFixed(1)}%'),
            _metric('Unplaced', '${m.unplacedCount}'),
            _metric('Offcuts', '${plan.offcuts.length}'),
            _metric('Stock used',
                '${m.usedStockM.toStringAsFixed(2)} m²'),
            const SizedBox(height: AppSpacing.sm),
            if (!plan.complete) ...<Widget>[
              Text('Missing pieces:', style: AppTypography.fieldLabel),
              for (final UnplacedPiece u in plan.unplaced)
                Text('· ${u.label} ×${u.missingQty} — ${u.reason}',
                    style: AppTypography.fieldValue),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _chooseable(c) ? () => _choose(c) : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue600,
                ),
                child: const Text('Choose plan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: AppTypography.fieldLabel)),
            Text(value, style: AppTypography.detailValue),
          ],
        ),
      );

  Future<void> _runBoth() async {
    final CutJobInput input = ref.read(cutSessionProvider).input!;
    setState(() {
      _running = true;
      _candA = null;
      _candB = null;
    });
    final List<CutRunOutcome> results = await Future.wait(<Future<CutRunOutcome>>[
      runAlone(input, _a!),
      runAlone(input, _b!),
    ]);
    if (!mounted) return;
    setState(() {
      _running = false;
      _candA = _Candidate(_a!, results[0]);
      _candB = _Candidate(_b!, results[1]);
    });
  }

  void _choose(_Candidate c) {
    final CutSessionState session = ref.read(cutSessionProvider);
    final CutRunOutcome outcome = c.outcome;
    // Install the chosen candidate as the session's current result and
    // open its layout screen.
    ref.read(cutSessionProvider.notifier).attachInput(
          session.input!,
          jobId: session.jobId,
          keepOutcome: false,
        );
    ref.read(cutSessionProvider.notifier).adopt(outcome, c.strategy);
    context.push(AppRoutes.toolCuttingRun);
  }
}
