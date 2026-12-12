/// Width breakpoints.
///
/// Kept small on purpose. The Home design has exactly two compositions — the
/// reference layout and a compact one — so a fussy breakpoint ladder would be
/// inventing behaviour the design does not specify.
library;

abstract final class AppBreakpoints {
  /// At or below this content width the compact type ramp and tighter gutter
  /// are used. 340 sits between the supported 320 and 360 test widths so that
  /// a 320dp device is compact and a 360dp device is not.
  static const double compactWidth = 340;

  /// Above this the Home column stops stretching and is centred.
  static const double wide = 600;
}
