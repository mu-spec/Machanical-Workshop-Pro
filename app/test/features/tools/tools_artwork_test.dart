/// Guards the six Tools artwork files and the optical scales derived from them.
///
/// **Not executed in the authoring workspace** — `flutter test` is prohibited by
/// the owner. These run locally.
///
/// Why this file exists: the optical multipliers in [ToolModule.all] are
/// *measurements of the shipped bytes*, not preferences. If a file is swapped,
/// re-exported at another size, or a multiplier is hand-edited, the dashboard
/// drifts out of balance — the exact defect the owner rejected in Phase 00, when
/// the motor read small next to the bearing. These tests re-derive the numbers
/// from the assets themselves so that cannot happen quietly.
///
/// ## How the pixels are read
///
/// The assets are WebP. Dart has no built-in WebP *or* PNG decoder, and adding a
/// dependency is forbidden without owner approval, so the images are decoded with
/// the same engine the app uses ([decodeImageFromList]). A hand-written container
/// parser was tried and abandoned: in a lossy WebP the `ALPH` chunk is itself
/// VP8L-compressed, so reading the alpha plane byte-for-byte would have required
/// a second decompressor and, worse, could have produced a plausible-looking
/// wrong mass.
///
/// `tester.runAsync` is used because image decoding is real async work that the
/// fake-async clock in `testWidgets` would never let finish.
library;

import 'dart:async' show Completer;
import 'dart:io' show File;
import 'dart:typed_data' show ByteData, Uint8List;
import 'dart:ui' as ui show Image, ImageByteFormat, decodeImageFromList;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/features/tools/domain/tool_module.dart';

/// A decoded asset, reduced to what the optical-mass check needs.
class _Asset {
  _Asset(this.width, this.height, this.mass, this.coverage);

  final int width;
  final int height;

  /// Total alpha mass in pixel units: sum(alpha) / 255.
  final double mass;

  /// Alpha mass as a fraction of the frame area.
  final double coverage;
}

Future<_Asset> _decode(String path) async {
  final File file = File(path);
  final Uint8List bytes = await file.readAsBytes();

  final ui.Image image = await _decodeImage(bytes);
  final ByteData? raw =
      await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (raw == null) {
    throw StateError('could not read raw RGBA from $path');
  }

  final Uint8List rgba = raw.buffer.asUint8List();
  double alphaSum = 0;
  for (int i = 3; i < rgba.length; i += 4) {
    alphaSum += rgba[i];
  }
  final double mass = alphaSum / 255.0;
  final double area = image.width * image.height.toDouble();

  return _Asset(image.width, image.height, mass, mass / area);
}

Future<ui.Image> _decodeImage(Uint8List bytes) {
  final Completer<ui.Image> completer = Completer<ui.Image>();
  ui.decodeImageFromList(bytes, (ui.Image image) => completer.complete(image));
  return completer.future;
}

/// Decodes every module's asset once, inside a real-async zone.
Future<Map<String, _Asset>> _decodeAll(WidgetTester tester) async {
  final Map<String, _Asset> result = <String, _Asset>{};
  await tester.runAsync(() async {
    for (final ToolModule m in ToolModule.all) {
      result[m.id] = await _decode(m.assetPath);
    }
  });
  return result;
}

void main() {
  group('Tools artwork files', () {
    test('the six modules are exactly the approved names in the approved order',
        () {
      expect(
        ToolModule.all.map((ToolModule m) => m.name).toList(),
        <String>[
          'Calculators',
          'Part Identifier',
          'Fabrication Tools',
          'Cutting Optimizer',
          'Materials Library',
          '3D Viewer',
        ],
      );
    });

    test('ids are unique and route-safe', () {
      final Set<String> ids =
          ToolModule.all.map((ToolModule m) => m.id).toSet();
      expect(ids, hasLength(ToolModule.all.length));
      for (final String id in ids) {
        expect(
          RegExp(r'^[a-z0-9-]+$').hasMatch(id),
          isTrue,
          reason: 'id "$id" must be lowercase letters, digits and hyphens only',
        );
      }
    });

    test('every module has a distinct asset under assets/images/tools/', () {
      final Set<String> paths =
          ToolModule.all.map((ToolModule m) => m.assetPath).toSet();
      expect(paths, hasLength(ToolModule.all.length),
          reason: 'two modules sharing one file would be a copy-paste slip',
      );
      for (final ToolModule m in ToolModule.all) {
        expect(m.assetPath, startsWith('assets/images/tools/'), reason: m.id);
        expect(m.assetPath, endsWith('.webp'), reason: m.id);
      }
    });

    test('every asset file exists on disk', () {
      // A path typo would otherwise surface only as a blank tile on a device.
      for (final ToolModule m in ToolModule.all) {
        expect(File(m.assetPath).existsSync(), isTrue,
            reason: 'missing asset for ${m.id}: ${m.assetPath}',
        );
      }
    });

    testWidgets('every asset decodes, is large enough, and carries real alpha',
        (WidgetTester tester) async {
      final Map<String, _Asset> assets = await _decodeAll(tester);
      expect(assets, hasLength(ToolModule.all.length));

      for (final ToolModule m in ToolModule.all) {
        final _Asset a = assets[m.id]!;

        // No upscaling. The owner required original quality, so no file may be
        // smaller than the frame it is drawn into at the reference width.
        expect(a.width, greaterThanOrEqualTo(256),
            reason: '${m.id} is ${a.width}px wide — too small for a 92dp frame '
                'at 3x, and enlarging it would be visible',
            );
        expect(a.height, greaterThanOrEqualTo(256), reason: m.id);

        // A baked-white background would paint a visible box on the canvas, and
        // an almost-empty file means the wrong one was committed.
        expect(a.coverage, lessThan(0.995),
            reason: '${m.id} is effectively opaque; the cut-out has been baked '
                'onto a background',
            );
        expect(a.coverage, greaterThan(0.20),
            reason: '${m.id} is nearly empty — check the right file is committed',
        );
      }
    });

    testWidgets('optical scales equalise rendered alpha area, within 6%',
        (WidgetTester tester) async {
      final Map<String, _Asset> assets = await _decodeAll(tester);

      // This must model what the screen actually composes, because the six
      // multipliers in [ToolModule.all] were measured this way. Three points
      // matter, and each was a real defect in the first version of this test:
      //
      //  1. Both tile and module screen draw the file with `BoxFit.contain`
      //     into a *shared* square frame, so on screen every source covers the
      //     same frame area regardless of how many pixels it happens to carry.
      //     Raw alpha counts therefore have to be divided by the source's own
      //     area first — that is exactly what [_Asset.coverage] already holds.
      //     Omitting that step ranked the 512px Part Identifier against 256px
      //     files purely by resolution: it owns 4x the pixels of its
      //     neighbours, which is how one tile read 166% above the mean.
      //  2. Coverage is a fraction of *area*, while `artworkScale` is a
      //     *linear* multiplier, so the rendered area scales with its square
      //     and not with the multiplier alone.
      //  3. Transparent margin is preserved rather than cropped, so coverage —
      //     not the ink's bounding box — is the correct apportionment basis.
      //
      // Together: rendered area = coverage * artworkScale^2. Expressed against
      // a 256px reference source that is
      // (alpha mass / source area) * (artworkScale * source width / 256)^2,
      // which is the form the multipliers were originally derived from.
      final List<double> rendered = <double>[];
      for (final ToolModule m in ToolModule.all) {
        final _Asset a = assets[m.id]!;
        final double scale2 = m.artworkScale * m.artworkScale;
        rendered.add(a.coverage * scale2);
      }
      final double mean =
          rendered.reduce((double a, double b) => a + b) / rendered.length;

      for (int i = 0; i < ToolModule.all.length; i++) {
        final ToolModule m = ToolModule.all[i];
        final _Asset a = assets[m.id]!;
        final double deviation = (rendered[i] - mean).abs() / mean;
        expect(
          deviation,
          lessThan(0.06),
          reason: '${m.name} (${a.width}px source, coverage '
              '${a.coverage.toStringAsFixed(4)}, scale ${m.artworkScale}) '
              'renders ${(deviation * 100).toStringAsFixed(1)}% away from the '
              'grid mean, so the six tiles are not optically balanced. '
              'Re-derive it from the file rather than nudging it.',
        );
      }
    });

    test('optical scales stay close enough to 1.0 to keep detail sharp', () {
      for (final ToolModule m in ToolModule.all) {
        expect(m.artworkScale, inInclusiveRange(0.8, 1.2),
            reason: '${m.id} scale ${m.artworkScale} would resample visibly',
        );
        expect(m.artworkScale, greaterThan(0),
            reason: 'a zero scale collapses the artwork to nothing',
        );
        expect(
          m.artworkScale,
          lessThanOrEqualTo(AppSizes.toolArtworkMaxScale),
          reason: '${m.id} would overflow the height reserved for the row in '
              'AppSizes.toolArtworkMaxScale',
        );
      }
    });

    test('the 3D Viewer is declared as an illustration, not a model', () {
      final ToolModule viewer =
          ToolModule.all.firstWhere((ToolModule m) => m.id == 'viewer3d');
      expect(viewer.semanticsLabel.toLowerCase(), contains('exploded'));
      expect(viewer.availability.toLowerCase(), contains('illustration'),
          reason: 'the tile must not imply a working 3D viewport',
      );
      expect(viewer.availability.toLowerCase(), contains('not interactive'));
    });
  });

  group('Honest unavailability', () {
    test('every module states it is not available, and says why', () {
      for (final ToolModule m in ToolModule.all) {
        expect(m.availability.length, greaterThan(80),
            reason: '${m.id} needs a real explanation, not a shrug',
        );
        expect(m.phase, matches(RegExp(r'^Phase 0[2-8]$')), reason: m.id);
        expect(m.capabilities, isNotEmpty, reason: m.id);
      }
    });

    test('no module copy claims a working feature or a result', () {
      // Blunt but effective: any of these would mean the screen promises
      // something the build cannot do.
      const List<String> banned = <String>[
        'coming soon',
        'calculate now',
        'try it',
        'results below',
        'sample result',
        'guaranteed',
      ];
      for (final ToolModule m in ToolModule.all) {
        final String blob = <String>[
          m.descriptor,
          m.availability,
          ...m.capabilities,
        ].join(' ').toLowerCase();
        for (final String word in banned) {
          expect(blob.contains(word), isFalse,
              reason: '${m.id} contains "$word"',
          );
        }
      }
    });

    test('byId resolves every module and returns null for an unknown id', () {
      for (final ToolModule m in ToolModule.all) {
        expect(ToolModule.byId(m.id)?.name, m.name);
      }
      expect(ToolModule.byId('nope'), isNull);
      expect(ToolModule.byId(''), isNull);
    });

    test('rights review is recorded as an internal gate', () {
      // The gate must not be lost. It lives in code as an internal release
      // record and is mirrored in docs/final-design/tools-tiles/README.md; the
      // owner ruled it must NOT be shown on a customer-facing screen. The
      // absence of that copy on screen is asserted in tools_screen_test.dart,
      // where every module screen is actually pumped.
      expect(toolArtworkProvenance.toLowerCase(), contains('rights'));
      expect(
        toolArtworkProvenance.toLowerCase(),
        contains('before public release'),
        reason: 'the release gate has to stay explicit',
      );
      expect(
        toolArtworkProvenance.toLowerCase(),
        contains('not rendered'),
        reason: 'the record must say it is internal, not UI copy',
      );
      expect(kToolArtworkMassTarget, greaterThan(0));
    });
  });
}
