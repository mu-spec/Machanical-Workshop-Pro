/// The one place the system bar styling is defined.
///
/// This exists because `main()` calling `SystemChrome.setSystemUIOverlayStyle`
/// once is not sufficient on its own: the overlay style is a *window* attribute,
/// and it is re-applied from the Android theme whenever the Activity is
/// recreated (theme change, dark mode toggle, process restore, some OEM
/// launchers). When `NormalTheme` did not carry the light navigation colours,
/// that re-application put a black navigation bar back under the app.
///
/// The fix is therefore two-part and both parts are needed:
///   1. `res/values/styles.xml` and `res/values-night/styles.xml` give
///      `NormalTheme` the same light navigation colours as `LaunchTheme`, so
///      the window default is correct.
///   2. the shell wraps its `Scaffold` in an [AnnotatedRegion], so the style is
///      asserted on every frame from inside the Flutter tree and survives any
///      re-application.
///
/// Colours are literals rather than `AppColors` references because this is
/// consumed from a `const` context.
library;

// SystemUiOverlayStyle, Brightness and the rest of the surface live in
// services. Importing material here was unnecessary and dragged in the
// deprecated SDK Material library.
import 'package:flutter/services.dart';

/// Light system styling for the whole app. Deliberately light-theme only:
/// Batch 1 has no dark mode, so status and navigation icons are always dark for
/// legibility against the cool off-white surface.
///
/// Both gesture navigation and three-button navigation are covered by the same
/// two attributes: `systemNavigationBarColor` paints the (three-button) bar, and
/// `systemNavigationBarIconBrightness` keeps the system controls dark on it.
/// Under enforced edge-to-edge (Android 15+, which `targetSdk 36` triggers) the
/// colour may be ignored by the platform and the app's own painted inset shows
/// through instead — [AppBottomNav] paints that region with the same surface
/// colour, so either path lands on a light bar.
const SystemUiOverlayStyle appSystemUiOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Color(0xFFF9FAFD),
  systemNavigationBarDividerColor: Color(0xFFDCE4EE),
  systemNavigationBarIconBrightness: Brightness.dark,
);
