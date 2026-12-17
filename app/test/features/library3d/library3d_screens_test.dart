/// mmodel-library and m67 widget smoke tests: the grid renders the
/// real manifest through a file-backed asset bundle, the viewer shows
/// the required chrome (panel, tool row, cube → details, status
/// states) and the tool buttons drive the session — no decoration
/// buttons.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/library3d/application/model_repository.dart';
import 'package:mwp_workshop/features/library3d/domain/model_manifest.dart';
import 'package:mwp_workshop/features/library3d/presentation/model_library_screen.dart';
import 'package:mwp_workshop/features/library3d/presentation/viewer_screen.dart';

/// Asset bundle that reads the real generated files from disk — the
/// test exercises the production parse path, not a stub.
class _FileBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final File f = File(key);
    if (!f.existsSync()) {
      throw FlutterError('asset missing: $key');
    }
    final Uint8List bytes = f.readAsBytesSync();
    return ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.lengthInBytes);
  }
}

ModelRepository _repo() => ModelRepository(bundle: _FileBundle());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mmodel-library', () {
    testWidgets('renders every manifest model as a card with honesty '
        'badges', (WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          modelRepositoryProvider.overrideWithValue(_repo()),
        ],
        child: const MaterialApp(home: ModelLibraryScreen()),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('library3d.grid')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('library3d.import')),
          findsOneWidget);
      expect(find.text('3D Models'), findsOneWidget);
      expect(
        find.text('Only licensed verified-scale models ship'),
        findsOneWidget,
      );

      final ModelManifest manifest = await _repo().loadManifest();
      for (final ModelEntry e in manifest.models) {
        expect(find.text(e.name), findsWidgets,
            reason: '${e.name} must appear in the grid');
      }
      // Certainty badges are visible, not hidden in a detail page.
      expect(
        find.textContaining('Verified'),
        findsWidgets,
      );
      expect(find.textContaining('Approx'), findsWidgets);
    });

    testWidgets('the import control is present and labelled honestly',
        (WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          modelRepositoryProvider.overrideWithValue(_repo()),
        ],
        child: const MaterialApp(home: ModelLibraryScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Import'), findsOneWidget);
      expect(
        find.textContaining('licensed verified-scale'),
        findsWidgets,
      );
    });
  });

  group('m67 viewer', () {
    testWidgets('shows the required chrome: title, subtitle, panel, '
        'tool row and cube → details', (WidgetTester tester) async {
      final ModelManifest manifest = await _repo().loadManifest();
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          modelRepositoryProvider.overrideWithValue(_repo()),
        ],
        child: MaterialApp(
          home: ModelViewerScreen(entry: manifest.models.first),
        ),
      ));
      // Loading state first, then the decoded model.
      expect(find.byKey(const ValueKey<String>('viewer3d.status.loading')),
          findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.text('3D Viewer'), findsOneWidget);
      expect(
        find.text('View and inspect mechanical components'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('viewer3d.panel')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('viewer3d.details')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('tool.rotate')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('tool.explode')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('tool.measure')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('tool.layers')),
          findsOneWidget);
      // All four tool labels are present — none of them is decoration.
      expect(find.text('Rotate'), findsOneWidget);
      expect(find.text('Explode'), findsOneWidget);
      expect(find.text('Measure'), findsOneWidget);
      expect(find.text('Layers'), findsOneWidget);
    });

    testWidgets('explode toggles the active tool and shows the slider',
        (WidgetTester tester) async {
      final ModelManifest manifest = await _repo().loadManifest();
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          modelRepositoryProvider.overrideWithValue(_repo()),
        ],
        child: MaterialApp(
          home: ModelViewerScreen(entry: manifest.models.first),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('tool.explode')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.byKey(const ValueKey<String>('viewer3d.explodeSlider')),
        findsOneWidget,
        reason: 'exploding shows real control, not just a colour change',
      );
    });

    testWidgets('an unknown model id lands in the unavailable state',
        (WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          modelRepositoryProvider.overrideWithValue(_repo()),
        ],
        child: const MaterialApp(
          home: ModelViewerScreen(entryId: 'does-not-exist'),
        ),
      ));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('viewer3d.status.unavailable')),
        findsOneWidget,
      );
      expect(find.text('Model unavailable'), findsOneWidget);
    });

    testWidgets('a corrupt asset lands in the honest failure state',
        (WidgetTester tester) async {
      // Bundle that returns garbage for every asset.
      final ModelRepository bad = ModelRepository(
        bundle: _BrokenBundle(),
      );
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          modelRepositoryProvider.overrideWithValue(bad),
        ],
        child: MaterialApp(
          home: ModelViewerScreen(
            entry: ModelEntry(
              id: 'x',
              family: 'test',
              name: 'Broken',
              path: 'assets/models/model_manifest.json',
              dimensions: const <ModelDimension>[],
              scaleConvention: 'm',
              source: 'test',
              licence: 'test',
              attribution: '',
              geometryRevision: 'g',
              components: const <ModelComponentInfo>[],
              animations: const <ModelAnimationInfo>[],
              explodeSupported: false,
              sectionCapability: 'clip-plane',
              triangleCount: 1,
              byteSize: 1,
              reviewStatus: 'pending-technical-review',
              tags: const <String>[],
              description: '',
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      // The manifest JSON is not a GLB → unavailableModel mapping.
      expect(
        find.byKey(const ValueKey<String>('viewer3d.status.unavailable')),
        findsOneWidget,
      );
    });
  });
}

class _BrokenBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final Uint8List junk =
        Uint8List.fromList(utf8.encode('this is not a glb at all'));
    return ByteData.view(junk.buffer);
  }
}
