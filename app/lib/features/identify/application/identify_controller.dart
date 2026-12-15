/// Cross-screen state for the identify flow.
///
/// The finder screens hold their own text input state (they stay alive on the
/// navigation stack, so "edit search" preserves every typed value by
/// construction). What *must* survive separately is:
///
///   * the last [MatchResult] and which family produced it — the matches
///     screen is a pushed route that renders it;
///   * the compare selection — chosen on matches, rendered on compare;
///   * recent lookups — the m19 dashboard's contextual list, session-scoped
///     (never persisted: a lookup history table would be user data nobody
///     asked to keep).
///
/// Pure Riverpod; no Flutter imports.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/identify_types.dart';

/// The user's entered dimensions at search time, canonical metres — echoed
/// on the matches screen so each candidate shows *entered vs catalogue*
/// side by side (task §9), without re-reading the finder's text fields.
class EnteredQuery {
  const EnteredQuery({
    this.summary = '',
    this.boreM,
    this.outerM,
    this.widthM,
    this.crossSectionM,
    this.majorDiaM,
    this.pitchM,
    this.topWidthM,
    this.toleranceM,
  });

  /// Header line, e.g. `20 × 47 × 14 mm · ±0.05 mm`.
  final String summary;
  final double? boreM;
  final double? outerM;
  final double? widthM;
  final double? crossSectionM;
  final double? majorDiaM;
  final double? pitchM;
  final double? topWidthM;
  final double? toleranceM;
}

class IdentifyState {
  const IdentifyState({
    this.result,
    this.resultFamily,
    this.resultQuery,
    this.compareSelection = const <String>{},
    this.recentLookups = const <String>[],
  });

  /// The most recent match result, or null (results route then shows the
  /// honest "run a search first" state instead of fabricating one).
  final MatchResult? result;

  /// Family key of [result] (`bearing`, `fastener`, …) — the matches screen
  /// uses it for its header and for "edit search" navigation.
  final String? resultFamily;

  /// What was searched (summary + entered values) for the header line and
  /// the entered-vs-catalogue evidence on each card.
  final EnteredQuery? resultQuery;

  /// Catalogue record ids ticked for comparison (m24). Bounded by the UI to
  /// [kCompareMax] so the table stays readable at large text scales.
  final Set<String> compareSelection;

  /// Session-scoped recent lookups, newest first, bounded.
  final List<String> recentLookups;

  IdentifyState copyWith({
    MatchResult? result,
    String? resultFamily,
    EnteredQuery? resultQuery,
    Set<String>? compareSelection,
    List<String>? recentLookups,
    bool clearResult = false,
  }) =>
      IdentifyState(
        result: clearResult ? null : (result ?? this.result),
        resultFamily:
            clearResult ? null : (resultFamily ?? this.resultFamily),
        resultQuery: clearResult ? null : (resultQuery ?? this.resultQuery),
        compareSelection: compareSelection ?? this.compareSelection,
        recentLookups: recentLookups ?? this.recentLookups,
      );
}

/// Maximum candidates the compare table accepts — two or three columns are
/// what the approved layout shows, and a wider table cannot be read on a
/// phone at 200 % text scale.
const int kCompareMax = 3;

class IdentifyController extends Notifier<IdentifyState> {
  @override
  IdentifyState build() => const IdentifyState();

  /// Publishes a fresh result (called by the finder screens after their own
  /// validation passed — the controller never re-validates, it never
  /// fabricates).
  void publishResult({
    required MatchResult result,
    required String family,
    required EnteredQuery query,
    String? lookupLabel,
  }) {
    final String label = (lookupLabel ?? query.summary).trim();
    final List<String> recents = <String>[
      if (label.isNotEmpty) label,
      ...state.recentLookups.where((String r) => r != label),
    ].take(6).toList();

    state = state.copyWith(
      result: result,
      resultFamily: family,
      resultQuery: query,
      recentLookups: recents,
      compareSelection: const <String>{},
    );
  }

  /// Clears the result (leaving results without one is fine; opening results
  /// *after* a clear shows the honest empty state).
  void clearResult() {
    state = state.copyWith(clearResult: true);
  }

  /// Toggles a compare checkbox. Refuses beyond [kCompareMax] by ignoring —
  /// the UI disables the checkbox and says why, this is the backstop.
  void toggleCompare(String recordId) {
    final Set<String> next = Set<String>.of(state.compareSelection);
    if (next.contains(recordId)) {
      next.remove(recordId);
    } else {
      if (next.length >= kCompareMax) return;
      next.add(recordId);
    }
    state = state.copyWith(compareSelection: next);
  }

  void clearCompare() {
    state = state.copyWith(compareSelection: const <String>{});
  }
}
