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
///   2. the app's `MaterialApp.router` builder wraps every route in an
///      [AnnotatedRegion] (and the shell wraps its `Scaffold` in one too), so
///      the style is asserted on every frame from inside the Flutter tree —
///      including screens outside the shell such as Welcome and Settings —
///      and survives any re-application.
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
/// Colour painted behind the three-button navigation controls.
///
/// One step below [AppColors.surface50] (the bar's own base) so the control
/// strip is a distinct surface instead of fading into the app above it, and the
/// same colour the shell paints into the inset under edge-to-edge. Identical in
/// both paths, so the strip cannot change shade depending on whether the
/// platform honours the colour.
const Color appNavigationBarColor = Color(0xFFEDF2F9);

/// Divider above the navigation controls.
///
/// Darkened from #DCE4EE, which was only 1.23:1 against the bar and read as
/// nothing at all on a physical device. [AppColors.borderStrong] gives the strip
/// a defined top edge at roughly 1.8:1, which is what makes the buttons look
/// like they sit on a surface rather than floating on the page.
const Color appNavigationBarDividerColor = Color(0xFFC7D3E2);

const SystemUiOverlayStyle appSystemUiOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: appNavigationBarColor,
  systemNavigationBarDividerColor: appNavigationBarDividerColor,
  // Near-black, not grey: at 20:1 against the bar the controls are already far
  // past WCAG AAA. The contrast that was missing was in the *surface*, above,
  // not in the icons.
  systemNavigationBarIconBrightness: Brightness.dark,
);
