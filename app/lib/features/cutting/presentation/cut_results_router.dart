/// Picks the right results screen for the session's mode: m49 (1D) or
/// m50 (2D). One `run` route so setup and reopen share the entry.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/cut_session.dart';
import '../domain/cut_types.dart';
import 'cut_plan_screen.dart';
import 'one_dimensional_screen.dart';

class CutResultsRouterScreen extends ConsumerWidget {
  const CutResultsRouterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CutSessionState session = ref.watch(cutSessionProvider);
    final CutMode mode = session.input?.mode ?? CutMode.cut2d;
    return mode == CutMode.cut1d
        ? const OneDimensionalScreen()
        : const CutPlanScreen();
  }
}
