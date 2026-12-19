/// m61 — Possible causes: the guided runner over the reviewed knowledge
/// record (troubleshooting engine).
///
/// Contract kept on screen: safety gate first (a triggering answer stops
/// the run and shows the exact hazards + stop guidance), then
/// differentiating questions with closed choices, then possible causes with
/// categorical standing (possible / supported / contradicted) and the
/// exact evidence that matched. No probability, no percentage, no health
/// score, no confirmed diagnosis. Backtracking = removing an answer; the
/// engine re-evaluates from scratch. No reviewed record ⇒ honest
/// insufficient-information state.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../data/machine_doctor_repository.dart';
import '../domain/knowledge_catalog.dart';
import '../domain/knowledge_types.dart';
import '../domain/troubleshooting_engine.dart';

class CauseAssessmentScreen extends ConsumerStatefulWidget {
  const CauseAssessmentScreen({super.key, required this.investigationId});

  final String investigationId;

  @override
  ConsumerState<CauseAssessmentScreen> createState() =>
      _CauseAssessmentScreenState();
}

class _CauseAssessmentScreenState extends ConsumerState<CauseAssessmentScreen> {
  Future<void> _save(InvestigationRow row, List<Answer> answers) async {
    await ref.read(machineDoctorRepositoryProvider).saveAnswers(
          row.id,
          answersJson: jsonEncode(
            answers.map((Answer a) => a.toJson()).toList(),
          ),
        );
  }

  Future<void> _answer(
    InvestigationRow row,
    List<Answer> current,
    String questionId,
    AnswerValue value, {
    String? observationId,
    String label = '',
  }) async {
    final Answer answer = Answer(
      questionId: questionId,
      value: value,
      observationId: observationId,
      label: label.isNotEmpty
          ? label
          : value == AnswerValue.yes
              ? 'Yes'
              : value == AnswerValue.no
                  ? 'No'
                  : 'Unknown',
    );
    await _save(
      row,
      <Answer>[...current, answer],
    );
  }

  Future<void> _removeAnswer(InvestigationRow row, List<Answer> current,
      String questionId) async {
    await _save(
      row,
      current.where((Answer a) => a.questionId != questionId).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MachineDoctorRepository repo =
        ref.watch(machineDoctorRepositoryProvider);
    return StreamBuilder<InvestigationRow?>(
      stream: repo.watchInvestigation(widget.investigationId),
      builder: (BuildContext context, AsyncSnapshot<InvestigationRow?> snap) {
        final InvestigationRow? row = snap.data;
        if (row == null) {
          return const Scaffold(
            backgroundColor: AppColors.canvas,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final EquipmentFamily family = EquipmentFamily.values.firstWhere(
          (EquipmentFamily f) => f.name == row.family,
          orElse: () => EquipmentFamily.pump,
        );
        final SymptomCategory symptom = SymptomCategory.values.firstWhere(
          (SymptomCategory s) => s.name == row.symptom,
          orElse: () => SymptomCategory.noise,
        );
        final KnowledgeRecord? record = findRecord(
          family: family,
          symptom: symptom,
          component: row.component.isEmpty ? null : row.component,
        );
        final List<Answer> answers = <Answer>[
          for (final Object? a in (jsonDecode(row.answersJson) as List<Object?>))
            Answer.fromJson(a! as Map<String, Object?>),
        ];
        return _RunnerBody(
          row: row,
          record: record,
          answers: answers,
          onAnswer: _answer,
          onRemove: _removeAnswer,
        );
      },
    );
  }
}

class _RunnerBody extends StatelessWidget {
  const _RunnerBody({
    required this.row,
    required this.record,
    required this.answers,
    required this.onAnswer,
    required this.onRemove,
  });

  final InvestigationRow row;
  final KnowledgeRecord? record;
  final List<Answer> answers;
  final Future<void> Function(
    InvestigationRow row,
    List<Answer> current,
    String questionId,
    AnswerValue value, {
    String? observationId,
    String label,
  }) onAnswer;
  final Future<void> Function(
    InvestigationRow row,
    List<Answer> current,
    String questionId,
  ) onRemove;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.pushNamed('machineDoctor');
    }
  }

  @override
  Widget build(BuildContext context) {
    // No reviewed record for this combination — honest insufficient state.
    if (record == null) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          backgroundColor: AppColors.canvas,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: () => _back(context),
            icon: const Icon(Icons.arrow_back_rounded),
            color: AppColors.navy900,
            tooltip: 'Back',
          ),
          title: const Text(
            'Possible causes',
            style: AppTypography.sectionTitle,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 40,
                      color: AppColors.ink400,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'No reviewed record for this combination',
                      style: AppTypography.emptyTitle,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'The shipped knowledge catalogue covers selected '
                      'family–symptom pairs. Nothing is invented when a '
                      'pair is missing — record the symptom, isolate the '
                      'equipment per your procedures, and route the job to '
                      'a qualified technician.',
                      style: AppTypography.emptyBody,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton(
                      onPressed: () => _back(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue600,
                      ),
                      child: const Text('Back'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final EngineView view = evaluate(record!, <String, Answer>{
      for (final Answer a in answers) a.questionId: a,
    });
    final Map<String, Answer> answerMap = <String, Answer>{
      for (final Answer a in answers) a.questionId: a,
    };

    // ── Safety escalation: stop state before any ordinary question ──
    if (view.screening.escalate) {
      return _Scaffold(
        onBack: () => _back(context),
        child: <Widget>[
          Container(
            key: const Key('causes-escalation'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE8A0A0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.stop_circle_outlined,
                      color: Color(0xFFB3261E),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Stop — do not continue this check',
                        style: AppTypography.cardTitle
                            .copyWith(color: const Color(0xFFB3261E)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final Hazard h in view.screening.hazards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                    child: Text('• ${h.label}', style: AppTypography.lightCardSubtitle),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  view.screening.guidance,
                  style: AppTypography.lightCardSubtitle,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(record!.escalation, style: AppTypography.lightCardSubtitle),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Stop conditions', style: AppTypography.fieldLabel),
          const SizedBox(height: AppSpacing.xs),
          for (final String s in record!.stopConditions)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text('• $s', style: AppTypography.lightCardSubtitle),
            ),
          const SizedBox(height: AppSpacing.lg),
          _AnswerHistory(
            answers: answers,
            questions: <Question>[
              ...record!.safetyGate.map(
                (SafetyQuestion s) => Question(id: s.id, text: s.text),
              ),
              ...record!.questions,
            ],
            onRemove: (String qid) => onRemove(row, answers, qid),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            key: const Key('causes-escalation-back'),
            onPressed: () => _back(context),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue600,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            ),
            child: Text(
              'Back to safety',
              style: AppTypography.actionLabel
                  .copyWith(color: AppColors.white),
            ),
          ),
        ],
      );
    }

    // ── The question card ──
    final String? nextId = view.nextQuestionId;
    SafetyQuestion? safetyQ;
    Question? question;
    if (nextId != null) {
      for (final SafetyQuestion s in record!.safetyGate) {
        if (s.id == nextId) {
          safetyQ = s;
        }
      }
      for (final Question q in record!.questions) {
        if (q.id == nextId) {
          question = q;
        }
      }
    }

    return _Scaffold(
      onBack: () => _back(context),
      child: <Widget>[
        Text(
          row.title.isNotEmpty ? row.title : 'Possible causes',
          style: AppTypography.pageTitle,
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Decision support only — not a confirmed diagnosis.',
          style: AppTypography.pageSubtitle
              .copyWith(color: AppColors.ink500),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (safetyQ != null) ...<Widget>[
          Container(
            key: const Key('causes-safety-question'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7E8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF0C36D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Safety first', style: AppTypography.fieldLabel),
                const SizedBox(height: AppSpacing.xs),
                Text(safetyQ!.text, style: AppTypography.optionTitle),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    for (final AnswerValue v in const <AnswerValue>[
                      AnswerValue.yes,
                      AnswerValue.no,
                      AnswerValue.unknown,
                    ])
                      FilledButton.tonal(
                        onPressed: () => onAnswer(
                          row,
                          answers,
                          safetyQ!.id,
                          v,
                        ),
                        child: Text(
                          v == AnswerValue.yes
                              ? 'Yes'
                              : v == AnswerValue.no
                                  ? 'No'
                                  : 'Unknown',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (question != null) ...<Widget>[
          Container(
            key: const Key('causes-question'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Differentiating question',
                  style: AppTypography.fieldLabel,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(question!.text, style: AppTypography.optionTitle),
                const SizedBox(height: AppSpacing.sm),
                if (question!.observations.isEmpty)
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: <Widget>[
                      for (final AnswerValue v in const <AnswerValue>[
                        AnswerValue.yes,
                        AnswerValue.no,
                        AnswerValue.unknown,
                      ])
                        FilledButton.tonal(
                          onPressed: () => onAnswer(
                            row,
                            answers,
                            question!.id,
                            v,
                          ),
                          child: Text(
                            v == AnswerValue.yes
                                ? 'Yes'
                                : v == AnswerValue.no
                                    ? 'No'
                                    : 'Unknown',
                          ),
                        ),
                    ],
                  )
                else
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      for (final String obs in question!.observations)
                        OutlinedButton(
                          onPressed: () => onAnswer(
                            row,
                            answers,
                            question!.id,
                            AnswerValue.observation,
                            observationId: obs,
                            label: obs,
                          ),
                          child: Text(obs),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (nextId == null) ...<Widget>[
          Container(
            key: const Key('causes-complete'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'All applicable questions answered',
                  style: AppTypography.lightCardTitle,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  view.uncertainty,
                  style: AppTypography.cardSubtitle
                      .copyWith(color: AppColors.ink500),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text('Possible causes', style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.sm),
        for (final CauseView cv in view.causeViews)
          _CauseCard(view: cv),
        const SizedBox(height: AppSpacing.lg),
        _AnswerHistory(
          answers: answers,
          questions: <Question>[
            ...record!.safetyGate.map(
              (SafetyQuestion s) => Question(id: s.id, text: s.text),
            ),
            ...record!.questions,
          ],
          onRemove: (String qid) => onRemove(row, answers, qid),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Safe next steps', style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        for (final String s in record!.nextSteps)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Text('• $s', style: AppTypography.lightCardSubtitle),
          ),
        const SizedBox(height: AppSpacing.md),
        Text('Stop conditions', style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        for (final String s in record!.stopConditions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Text('• $s', style: AppTypography.lightCardSubtitle),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          record!.escalation,
          style: AppTypography.cardSubtitle.copyWith(color: AppColors.ink600),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Sources', style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        for (final SourceRef src in record!.sources)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              '${src.document} — ${src.section}'
              '${src.revision != null ? ' (${src.revision})' : ''}'
              '${src.reviewStatus == ReviewStatus.sourced ? ' · pending independent technical review' : ''}',
              style: AppTypography.cardSubtitle
                  .copyWith(color: AppColors.ink500),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          key: const Key('causes-continue-inspection'),
          onPressed: nextId == null && !view.screening.escalate
              ? () {
                  final String? machine = row.machineId;
                  context.pushNamed(
                    'serviceLog',
                    queryParameters: machine == null
                        ? <String, String>{}
                        : <String, String>{'machine': machine},
                  );
                }
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blue600,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          ),
          child: Text(
            'Continue inspection',
            style: AppTypography.actionLabel.copyWith(
              color: nextId == null && !view.screening.escalate
                  ? AppColors.white : AppColors.ink600,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Answered ${view.answeredCount} · unknown ${view.unknownCount} — '
          'removing an answer re-evaluates from scratch.',
          style: AppTypography.cardSubtitle
              .copyWith(color: AppColors.ink500),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Scaffold extends StatelessWidget {
  const _Scaffold({required this.child, required this.onBack});

  final List<Widget> child;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('causes-back'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Possible causes', style: AppTypography.sectionTitle),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _CauseCard extends StatelessWidget {
  const _CauseCard({required this.view});

  final CauseView view;

  static const Map<CauseStanding, String> _labels = <CauseStanding, String>{
    CauseStanding.possible: 'Possible',
    CauseStanding.supported: 'Supported by answers',
    CauseStanding.contradicted: 'Contradicted by answers',
  };

  static const Map<CauseStanding, Color> _colors = <CauseStanding, Color>{
    CauseStanding.possible: AppColors.ink500,
    CauseStanding.supported: Color(0xFF1B7F4C),
    CauseStanding.contradicted: Color(0xFF9A3412),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('cause-${view.cause.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(view.cause.title, style: AppTypography.lightCardTitle),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface100,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _labels[view.standing]!,
                  style: AppTypography.statusChip.copyWith(
                    color: _colors[view.standing],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(view.cause.detail, style: AppTypography.lightCardSubtitle),
          if (view.evidence.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Consistent with: ${view.evidence.join(', ')}',
              style: AppTypography.cardSubtitle
                  .copyWith(color: const Color(0xFF1B7F4C)),
            ),
          ],
          if (view.gaps.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Challenged by: ${view.gaps.join(', ')}',
              style: AppTypography.cardSubtitle
                  .copyWith(color: const Color(0xFF9A3412)),
            ),
          ],
          if (view.cause.safeSteps.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            for (final String s in view.cause.safeSteps)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Text(
                  '• $s',
                  style: AppTypography.cardSubtitle
                      .copyWith(color: AppColors.ink600),
                ),
              ),
          ],
          if (view.cause.stopConditions.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            for (final String s in view.cause.stopConditions)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Text(
                  'Stop: $s',
                  style: AppTypography.cardSubtitle
                      .copyWith(color: const Color(0xFF9A3412)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AnswerHistory extends StatelessWidget {
  const _AnswerHistory({
    required this.answers,
    required this.questions,
    required this.onRemove,
  });

  final List<Answer> answers;
  final List<Question> questions;
  final ValueChanged<String> onRemove;

  String _text(String questionId) {
    for (final Question q in questions) {
      if (q.id == questionId) {
        return q.text;
      }
    }
    return questionId;
  }

  @override
  Widget build(BuildContext context) {
    if (answers.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Answered so far (tap × to change an answer)', style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        for (final Answer a in answers)
          Container(
            key: Key('answer-${a.questionId}'),
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${_text(a.questionId)} — ${a.label}',
                    style: AppTypography.lightCardSubtitle,
                  ),
                ),
                IconButton(
                  key: Key('answer-remove-${a.questionId}'),
                  onPressed: () => onRemove(a.questionId),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: AppColors.ink400,
                  tooltip: 'Change this answer',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
