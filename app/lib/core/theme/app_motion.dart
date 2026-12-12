/// Motion tokens, with reduced-motion honoured everywhere.
///
/// Every animated widget in the app reads its duration from here rather than
/// hard-coding one, so a single check of [AppMotion.of] controls the whole
/// experience. When the platform reports `disableAnimations` (Android's
/// "Remove animations" accessibility setting), durations collapse to zero and
/// animated widgets settle instantly instead of moving.
library;

import 'package:flutter/widgets.dart';

abstract final class AppMotion {
  /// Brief press feedback on cards, chips and buttons.
  static const Duration press = Duration(milliseconds: 110);

  /// Enter/exit transition for content appearing or disappearing.
  static const Duration enter = Duration(milliseconds: 220);

  /// Route transitions.
  static const Duration route = Duration(milliseconds: 240);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuint;

  /// Resolves the effective duration, honouring the OS reduced-motion flag.
  static Duration resolve(BuildContext context, Duration duration) {
    final MediaQueryData? mq = MediaQuery.maybeOf(context);
    // `disableAnimations` is a bool, so the default is a compile-time constant
    // and the whole expression can live in one `final` without a mutable
    // intermediate.
    final bool reduce = mq?.disableAnimations ?? false;
    return reduce ? Duration.zero : duration;
  }

  static bool isReduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;
}
