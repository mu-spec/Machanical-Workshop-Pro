import '../../test/support/workshop_profile_fake.dart';

import 'dart:io';
// A rendering harness, NOT part of the verification suite.
//
// It lives outside `test/` on purpose: `flutter test` only walks `test/`, so this
// file never runs in CI and cannot turn into a golden that has to be regenerated
// on every theme tweak. It exists so the screenshots in the Batch 4 report can be
// reproduced on demand with the real fonts, real artwork and real icon glyphs:
//
//   flutter test tool/preview/preview_capture.dart --update-goldens
//
// Without the font loading below, flutter_test draws every glyph as a solid box
// (the Ahem test font) and every icon as an empty square, which is why a naive
// test-side screenshot is not evidence of anything visual.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
// ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/onboarding/presentation/onboarding_flow_screen.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';
import 'package:mwp_workshop/features/settings/presentation/settings_screen.dart';
import 'package:mwp_workshop/features/settings/presentation/units_screen.dart';

class _Repo with WorkshopProfileFake implements SettingsRepository {
  _Repo(this._s);
  AppSettingsSnapshot _s;
  @override
  Stream<AppSettingsSnapshot> watch() async* {
    yield _s;
  }

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    _s = _s.copyWith(unitSystem: system);
  }

  @override
  Future<void> completeOnboarding() async {
    _s = _s.copyWith(onboardingCompleted: true);
  }

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {
    _s = _s.copyWith(unitSystem: system, onboardingCompleted: true);
  }
}

final GlobalKey _key = GlobalKey();

/// Captures the current frame as a PNG.
///
/// `matchesGoldenFile` is the supported way to rasterize a widget tree from a
/// test; hand-rolled `toImage` calls hang in the test binding. Run with
/// `--update-goldens` to write the files.
Future<void> _shot(WidgetTester tester, String name) async {
  await _precache(tester);
  await tester.pumpAndSettle();
  await expectLater(
    find.byKey(_key),
    matchesGoldenFile('goldens/$name.png'),
  );
}

Widget _app(Widget home, {double textScale = 1}) {
  return RepaintBoundary(
    key: _key,
    child: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: home,
      ),
    ),
  );
}

/// Loads the bundled Manrope faces into the test font collection.
///
/// Without this every glyph is drawn with the Ahem test font — solid black
/// boxes — because flutter_test deliberately ships no real typography. The files
/// loaded here are the same ones the app bundles, so the capture shows the real
/// type.
Future<void> _loadFonts() async {
  final FontLoader loader = FontLoader('Manrope');
  for (final String weight in <String>['400', '500', '600', '700', '800']) {
    loader.addFont(
      File('assets/fonts/Manrope-$weight.ttf')
          .readAsBytes()
          .then((Uint8List b) => ByteData.view(b.buffer)),
    );
  }
  await loader.load();

  // The Material icon glyphs are a second font family. Without it every Icon
  // renders as an empty box, which is not what the screen looks like.
  final FontLoader icons = FontLoader('MaterialIcons')
    ..addFont(
      File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
        'material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes().then((Uint8List b) => ByteData.view(b.buffer)),
    );
  await icons.load();
}

/// Decodes every image asset used on the captured screens.
///
/// flutter_test does not decode assets automatically, so the hero renders stay
/// blank until they are resolved through the precache pipeline.
Future<void> _precache(WidgetTester tester) async {
  final BuildContext element = tester.element(find.byType(MaterialApp).first);
  final Map<String, ImageProvider> images = <String, ImageProvider>{
    for (final String name in <String>[
      'hero-diagnose',
      'hero-fabricate',
      'hero-find-a-part',
    ])
      name: AssetImage('assets/images/$name.webp'),
  };
  await tester.runAsync(() async {
    for (final MapEntry<String, ImageProvider> e in images.entries) {
      // ignore: avoid_print
      await precacheImage(e.value, element);
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('capture', (tester) async {
    // A phone viewport, not the 800x600 default. Set on the tester so it is reset
    // automatically when the test ends.
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final _Repo repo = _Repo(
      const AppSettingsSnapshot(
        unitSystem: UnitSystem.metric,
        onboardingCompleted: false,
      ),
    );
    Widget wrap(Widget child) => ProviderScope(
          overrides: <Override>[
            settingsRepositoryProvider.overrideWithValue(repo),
          ],
          child: _app(child),
        );

    await tester.pumpWidget(
      wrap(OnboardingFlowScreen(onFinished: () {})),
    );
    await _shot(tester, '01-welcome');

    await tester.tap(find.text('Get started'));
    await _shot(tester, '02-units-onboarding');

    await tester.pumpWidget(wrap(const SettingsScreen()));
    await _shot(tester, '03-settings');

    await tester.pumpWidget(
      wrap(const UnitsScreen(mode: UnitsScreenMode.settings)),
    );
    await _shot(tester, '04-units-settings');
  });
}
