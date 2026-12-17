/// m73 — Motion readout (Phase 09 §6).
///
/// Live readout of the shared studio session: input speed and
/// direction, output speed/direction/ratio for a chosen component,
/// angular and linkage displacement, simulation time, validation
/// state, and bounded graphs drawn ONLY from numbers the deterministic
/// kinematics engine computes — no fabricated forces, stresses or
/// efficiency claims anywhere on this screen.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/phase09_repository.dart';
import '../application/studio_controller.dart';
import '../application/studio_providers.dart';
import '../domain/assembly_dto.dart';
import '../domain/constraints.dart';
import '../domain/kinematics_engine.dart';
import '../domain/linkage_kinematics.dart';
import '../domain/studio_types.dart';

class MotionReadoutScreen extends ConsumerStatefulWidget {
  const MotionReadoutScreen({super.key});

  @override
  ConsumerState<MotionReadoutScreen> createState() =>
      _MotionReadoutScreenState();
}

class _MotionReadoutScreenState extends ConsumerState<MotionReadoutScreen> {
  String? _outputId;
  bool _saving = false;

  Future<void> _save() async {
    final StudioController c = ref.read(studioControllerProvider);
    final MechanicalAssemblyRepository repo =
        MechanicalAssemblyRepository(ref.read(appDatabaseProvider));
    setState(() => _saving = true);
    try {
      final MechanicalAssembly saved = c.assembly;
      final ({String id, int revision}) r = await repo.save(c.persistedId, saved);
      c.markSaved(r.id, savedDocument: saved, revision: r.revision);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Saved · revision ${r.revision}'),
            duration: const Duration(seconds: 1)));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Save failed — nothing was written.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StudioController c = ref.watch(studioControllerProvider);
    final KinematicsModel kin = c.kinematics;
    final List<ValidationIssue> issues = kin.issues;
    final List<ValidationIssue> errors =
        issues.where((ValidationIssue i) => i.isBlocking).toList();
    final List<ValidationIssue> warnings =
        issues.where((ValidationIssue i) => !i.isBlocking).toList();

    // Output component options: everything that can rotate (skip belts).
    final List<StudioComponent> options = c.assembly.components
        .where((StudioComponent e) => e.kind != StudioComponentKind.belt)
        .toList();
    StudioComponent? output;
    if (_outputId != null) {
      output = c.assembly.componentById(_outputId!);
    }
    output ??= options
        .where((StudioComponent e) => e.kind != StudioComponentKind.gear)
        .firstOrNull;
    output ??= options.firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(c),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, AppSpacing.xs, AppSpacing.gutter,
                    AppSpacing.xl),
                children: <Widget>[
                  _statusCard(errors, warnings),
                  const SizedBox(height: AppSpacing.sm),
                  _inputCard(c, kin),
                  const SizedBox(height: AppSpacing.sm),
                  if (output != null) ...<Widget>[
                    _outputCard(c, kin, output, options),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (c.assembly.components
                      .any((StudioComponent e) =>
                          e.kind == StudioComponentKind.linkage)) ...<Widget>[
                    _linkageCard(c),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  _timeCard(c),
                  const SizedBox(height: AppSpacing.sm),
                  _graphCard(c, output),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: const Icon(Icons.save_rounded, size: 18),
                          label: const Text('Save assembly'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.blue600,
                            minimumSize:
                                const Size(0, AppSizes.actionHeight),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              context.pushNamed('assemblyExport'),
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: const Text('Export'),
                          style: OutlinedButton.styleFrom(
                            minimumSize:
                                const Size(0, AppSizes.actionHeight),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'All values come from the deterministic kinematics '
                    'engine. No forces, stresses or efficiency are '
                    'computed in this release.',
                    style: AppTypography.cardSubtitle
                        .copyWith(color: AppColors.ink500, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(StudioController c) {
    return Container(
      height: AppSizes.settingsHeaderHeight,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.smm),
      child: Row(
        children: <Widget>[
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => context.pop(),
              borderRadius: BorderRadius.circular(AppRadius.thumbWell),
              child: const SizedBox(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                child: Icon(Icons.arrow_back_rounded,
                    size: 24, color: AppColors.navy900),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Motion readout', style: AppTypography.pageTitle),
                Text(c.assembly.name,
                    style: AppTypography.pageSubtitle.copyWith(fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Reset simulation time',
            excludeSemantics: true,
            child: IconButton(
              onPressed: c.resetSimulation,
              icon: const Icon(Icons.replay_rounded),
              tooltip: 'Reset time',
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(List<ValidationIssue> errors, List<ValidationIssue> warnings) {
    final Color color;
    final IconData icon;
    final String text;
    if (errors.isNotEmpty) {
      color = AppColors.danger;
      icon = Icons.error_outline;
      text = errors.first.message;
    } else if (warnings.isNotEmpty) {
      color = AppColors.statusWarningFg;
      icon = Icons.warning_amber_rounded;
      text = warnings.first.message;
    } else {
      color = AppColors.statusSuccessFg;
      icon = Icons.check_circle_outline;
      text = 'Valid — every constraint pair resolves deterministically.';
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.smm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  errors.isNotEmpty
                      ? 'Blocked'
                      : warnings.isNotEmpty
                          ? 'Running with ${warnings.length} warning(s)'
                          : 'Valid',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: color),
                ),
                const SizedBox(height: 2),
                Text(text,
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.ink600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputCard(StudioController c, KinematicsModel kin) {
    final StudioComponent? motor = c.assembly.components
        .where((StudioComponent e) => e.kind == StudioComponentKind.motor)
        .firstOrNull;
    return _card(
      title: 'Input',
      child: Row(
        children: <Widget>[
          _stat('Speed',
              '${kin.inputSpeedRpm.toStringAsFixed(0)} RPM'),
          _stat('Direction', kin.inputDirection.label),
          _stat('Motor', motor?.name ?? '—'),
        ],
      ),
    );
  }

  Widget _outputCard(StudioController c, KinematicsModel kin,
      StudioComponent output, List<StudioComponent> options) {
    final double omega = kin.componentSpeedRad[output.id] ?? 0;
    final double rpm = radPerSecToRpm(omega.abs());
    final String dir = omega.abs() < 1e-9
        ? 'stationary'
        : (omega > 0 ? 'CCW' : 'CW');
    final double ratio =
        kin.inputSpeedRpm.abs() < 1e-9 ? 0 : rpm / kin.inputSpeedRpm.abs();

    // Angular displacement since the persisted baseline (degrees).
    final double baseline = output.rotationRad;
    final double angleNow =
        c.currentFrame().angles[output.id] ?? baseline;
    final double dispDeg = (angleNow - baseline) * 180 / math.pi;

    return _card(
      title: 'Output',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (options.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: DropdownButton<String>(
                value: output.id,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                items: <DropdownMenuItem<String>>[
                  for (final StudioComponent o in options)
                    DropdownMenuItem<String>(
                        value: o.id, child: Text(o.name)),
                ],
                onChanged: (String? v) =>
                    setState(() => _outputId = v),
              ),
            ),
          Row(
            children: <Widget>[
              _stat('Speed', '${rpm.toStringAsFixed(1)} RPM'),
              _stat('Direction', dir),
              _stat('Ratio', formatRatio(ratio)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              _stat('Angular displacement',
                  '${dispDeg.toStringAsFixed(1)}°'),
              _stat('ω', '${omega.toStringAsFixed(2)} rad/s'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _linkageCard(StudioController c) {
    final StudioComponent linkage = c.assembly.components
        .where((StudioComponent e) => e.kind == StudioComponentKind.linkage)
        .first;
    final LinkagePose? pose = c.currentFrame().linkagePoses[linkage.id];
    String displacement = '—';
    if (pose != null) {
      // Displacement of joint R from its t=0 rest position.
      final LinkagePose? rest = poseAtRest(linkage);
      if (rest != null) {
        final double dx = pose.rockerJointX - rest.rockerJointX;
        final double dy = pose.rockerJointY - rest.rockerJointY;
        displacement =
            '${(math.sqrt(dx * dx + dy * dy) * 1000).toStringAsFixed(1)} mm';
      }
    }
    return _card(
      title: 'Four-bar linkage',
      child: Row(
        children: <Widget>[
          _stat('Component', linkage.name),
          _stat('Linkage displacement (joint R)', displacement),
          _stat('Crank angle',
              '${pose == null ? '—' : (pose.crankAngle * 180 / math.pi).toStringAsFixed(1)}°'),
        ],
      ),
    );
  }

  /// Joint R position at crank angle 0 (branch preserved).
  LinkagePose? poseAtRest(StudioComponent linkage) {
    final double? a = linkage.dims.crankM;
    final double? b = linkage.dims.couplerM;
    final double? cc = linkage.dims.rockerM;
    final double? d = linkage.dims.groundM;
    if (a == null || b == null || cc == null || d == null) return null;
    final double theta = linkage.dims.crankAngle0 ?? 0;
    final double ax = a * math.cos(theta);
    final double ay = a * math.sin(theta);
    final double l = math.sqrt((d - ax) * (d - ax) + ay * ay);
    if (l < 1e-9) return null;
    final double t = (l * l + b * b - cc * cc) / (2 * l);
    double h2 = b * b - t * t;
    if (h2 < 0) return null; // not assemblable at this angle
    final double h = math.sqrt(h2);
    final int sign = (linkage.dims.branch ?? 1) >= 0 ? 1 : -1;
    final double ex = (d - ax) / l;
    final double ey = -ay / l;
    final double bx = ax + t * ex + sign * h * (-ey);
    final double by = ay + t * ey + sign * h * ex;
    final double rockerAngle = math.atan2(by, bx - d);
    return LinkagePose(
      crankAngle: theta,
      crankJointX: ax,
      crankJointY: ay,
      rockerJointX: bx,
      rockerJointY: by,
      rockerAngle: rockerAngle,
      singular: false,
      reachable: true,
    );
  }

  Widget _timeCard(StudioController c) {
    return _card(
      title: 'Simulation time',
      child: Row(
        children: <Widget>[
          _stat('t', '${c.clock.time.toStringAsFixed(2)} s'),
          _stat('Playback', '${c.clock.playbackSpeed}×'),
          _stat('Status', c.clock.playing ? 'running' : 'paused'),
        ],
      ),
    );
  }

  Widget _graphCard(StudioController c, StudioComponent? output) {
    if (output == null) return const SizedBox.shrink();
    // 160 samples over the last 8 s (or from 0 when younger), straight
    // from frameAt — bounded, deterministic, real numbers only.
    const int n = 160;
    final double t1 = c.clock.time;
    final double t0 = math.max(0, t1 - 8);
    final double dt = (t1 - t0) / (n - 1);
    final List<double> xs = List<double>.generate(
        n, (int i) => t0 + i * dt);
    final List<double> ys = <double>[
      for (final double t in xs)
        (frameAt(c.assembly, c.kinematics, t).angles[output.id] ?? 0) *
            180 /
            math.pi
    ];
    return _card(
      title: 'Angular displacement vs simulation time — ${output.name}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Window ${t0.toStringAsFixed(1)}–${t1.toStringAsFixed(1)} s · '
            'degrees · ${t1 < 8 ? 'from start' : 'last 8 s'}',
            style: AppTypography.cardSubtitle
                .copyWith(color: AppColors.ink500, fontSize: 11),
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: 140,
            width: double.infinity,
            child: CustomPaint(
              painter: _LineGraphPainter(xs: xs, ys: ys),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.smm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy900)),
          const SizedBox(height: AppSpacing.xs),
          child,
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label,
              style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.ink400,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy900)),
        ],
      ),
    );
  }
}

class _LineGraphPainter extends CustomPainter {
  const _LineGraphPainter({required this.xs, required this.ys});

  final List<double> xs;
  final List<double> ys;

  @override
  void paint(Canvas canvas, Size size) {
    const double padL = 34;
    const double padB = 16;
    final Rect plot = Rect.fromLTRB(
        padL, 4, size.width - 6, size.height - padB);

    // Frame.
    canvas.drawRect(
        plot,
        Paint()
          ..color = AppColors.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);

    double yMin = ys.isEmpty ? 0 : ys.reduce(math.min);
    double yMax = ys.isEmpty ? 0 : ys.reduce(math.max);
    if ((yMax - yMin).abs() < 1e-9) {
      yMin -= 1;
      yMax += 1;
    }
    final double xMin = xs.isEmpty ? 0 : xs.first;
    final double xMax = xs.isEmpty ? 1 : xs.last;

    Offset at(int i) {
      final double fx =
          (xs[i] - xMin) / (xMax - xMin == 0 ? 1 : xMax - xMin);
      final double fy =
          (ys[i] - yMin) / (yMax - yMin);
      return Offset(plot.left + fx * plot.width,
          plot.bottom - fy * plot.height);
    }

    if (ys.length > 1) {
      final Path path = Path()..moveTo(at(0).dx, at(0).dy);
      for (int i = 1; i < ys.length; i++) {
        path.lineTo(at(i).dx, at(i).dy);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = AppColors.blue600
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }

    // Axis labels (real sample ranges — nothing implied).
    _text(canvas, '${yMax.toStringAsFixed(0)}°',
        Offset(2, plot.top - 2));
    _text(canvas, '${yMin.toStringAsFixed(0)}°',
        Offset(2, plot.bottom - 10));
    _text(canvas, '${xMin.toStringAsFixed(1)}s',
        Offset(plot.left, plot.bottom + 2));
    _text(canvas, '${xMax.toStringAsFixed(1)}s',
        Offset(plot.right - 30, plot.bottom + 2));
  }

  void _text(Canvas canvas, String s, Offset at) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: const TextStyle(fontSize: 9, color: AppColors.ink400),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant _LineGraphPainter oldDelegate) =>
      oldDelegate.xs != xs || oldDelegate.ys != ys;
}
