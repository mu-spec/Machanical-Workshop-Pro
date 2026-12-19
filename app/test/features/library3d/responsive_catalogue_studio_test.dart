/// Responsive regression cases for owner-side execution; not run in Arena.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/library3d/domain/model_manifest.dart';
import 'package:mwp_workshop/features/library3d/presentation/model_library_screen.dart';
import 'package:mwp_workshop/features/studio/application/studio_providers.dart';
import 'package:mwp_workshop/features/studio/presentation/studio_screen.dart';

const String longName =
    'Long workshop assembly and mechanical component catalogue name';
const ModelEntry entry = ModelEntry(
  id: 'responsive-example', family: 'Mechanical components', name: longName,
  path: 'unused.glb', dimensions: <ModelDimension>[], scaleConvention: 'metres',
  source: 'original-procedural', licence: 'test', attribution: 'test',
  geometryRevision: '1', components: <ModelComponentInfo>[],
  animations: <ModelAnimationInfo>[], explodeSupported: false,
  sectionCapability: 'clip-plane', triangleCount: 1, byteSize: 1,
  reviewStatus: 'pending', tags: <String>[],
);

Widget _app(Widget home, double scale) => MaterialApp(
  theme: AppTheme.light(),
  builder: (BuildContext context, Widget? child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

void main() {
  for (final double width in <double>[320, 360, 390, 412]) {
    for (final double scale in <double>[1, 2]) {
      testWidgets('catalogue names wrap at $width dp and ${scale}x',
          (WidgetTester tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(
          overrides: <Override>[
            manifestProvider.overrideWith((Ref ref) async => <ModelEntry>[entry]),
            importedModelsProvider.overrideWith(
              (Ref ref) => Stream<List<ModelDocumentRow>>.value(<ModelDocumentRow>[])),
          ],
          child: _app(const ModelLibraryScreen(), scale),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        final Finder name = find.text(longName);
        expect(name, findsOneWidget);
        expect(tester.widget<Text>(name).maxLines, isNull);
        expect(tester.renderObject<RenderParagraph>(name).didExceedMaxLines, isFalse);
        expect(find.byKey(const ValueKey<String>('library3d.import')), findsOneWidget);
      });

      testWidgets('studio controls remain available at $width dp and ${scale}x',
          (WidgetTester tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(
          child: _app(const StudioScreen(assemblyId: null), scale),
        ));
        await tester.pump();
        final ProviderContainer container = ProviderScope.containerOf(
            tester.element(find.byType(StudioScreen)));
        container.read(studioControllerProvider).rename(longName);
        await tester.pump();
        expect(find.text(longName), findsOneWidget);
        for (final String label in <String>['Properties', 'Motion', 'Export']) {
          final Finder action = find.text(label);
          expect(action, findsOneWidget);
          await tester.ensureVisible(action);
          await tester.pump();
          expect(tester.getSize(action).width, greaterThan(35));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
