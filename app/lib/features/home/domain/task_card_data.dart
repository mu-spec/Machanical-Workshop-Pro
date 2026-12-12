/// The three Home task cards.
///
/// Copy, artwork and per-asset geometry live together because they are tuned
/// against each other: the artwork offsets exist to stop each specific subject
/// colliding with its specific text block.
library;

import 'package:flutter/widgets.dart';

import '../../../core/theme/app_spacing.dart';

@immutable
class TaskCardData {
  const TaskCardData({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.artworkHeightNormal,
    required this.artworkHeightCompact,
    required this.artworkRightOffset,
    required this.semanticLabel,
  });

  final String id;
  final String title;

  /// Rendered with an explicit line break, matching the approved design's
  /// two-line subtitle ("Bearings · Fasteners" / "Seals · Standard Parts").
  final String subtitle;

  final String assetPath;

  /// Artwork **frame** height at the reference width. The visible subject is a
  /// fraction of this (88% / 76% / 77% for bearing / reducer / motor), which is
  /// why these differ per asset even though the subjects are meant to look
  /// similar in size.
  final double artworkHeightNormal;

  /// Artwork frame height when the layout is compact.
  final double artworkHeightCompact;

  /// How far the artwork is pulled toward the card edge at normal width.
  /// Tuned per asset so no subject touches the clip.
  final double artworkRightOffset;

  /// Spoken description for screen readers — describes the machine, since the
  /// image itself is decorative once the title has been read.
  final String semanticLabel;

  /// The three cards, in order.
  ///
  /// Artwork frame heights come from measured alpha bounds of the supplied
  /// files, so the rendered subjects keep the ratios approved in the v2 design
  /// (114.0 : 107.4 : 111.9) instead of collapsing to one visual size.
  static const List<TaskCardData> all = <TaskCardData>[
    TaskCardData(
      id: 'find-a-part',
      title: 'Find a Part',
      subtitle: 'Bearings · Fasteners\nSeals · Standard Parts',
      assetPath: 'assets/images/hero-find-a-part.webp',
      artworkHeightNormal: AppSizes.artworkFrameBearing,
      artworkHeightCompact: AppSizes.artworkFrameBearingCompact,
      artworkRightOffset: AppSizes.artworkOffsetBearing,
      semanticLabel: 'Ball bearing',
    ),
    TaskCardData(
      id: 'fabricate',
      title: 'Fabricate',
      subtitle: 'Patterns · Developments\nReducers · Transitions',
      assetPath: 'assets/images/hero-fabricate.webp',
      artworkHeightNormal: AppSizes.artworkFrameReducer,
      artworkHeightCompact: AppSizes.artworkFrameReducerCompact,
      artworkRightOffset: AppSizes.artworkOffsetReducer,
      semanticLabel: 'Sheet-metal cone reducer',
    ),
    TaskCardData(
      id: 'diagnose',
      title: 'Diagnose',
      subtitle: 'System Checks · Faults\nMaintenance',
      assetPath: 'assets/images/hero-diagnose.webp',
      artworkHeightNormal: AppSizes.artworkFrameMotor,
      artworkHeightCompact: AppSizes.artworkFrameMotorCompact,
      artworkRightOffset: AppSizes.artworkOffsetMotor,
      semanticLabel: 'Electric motor',
    ),
  ];

  /// Resolves the artwork height for the current width class.
  ///
  /// Takes the already-resolved `compact` flag rather than a raw width so the
  /// breakpoint lives in exactly one place ([AppBreakpoints]).
  double heightFor({required bool compactWidth}) =>
      compactWidth ? artworkHeightCompact : artworkHeightNormal;
}
