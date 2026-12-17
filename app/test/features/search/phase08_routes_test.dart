/// Phase 08 routing and search consistency: every new public path is
/// registered in the router source, every search entry points at a
/// route that exists, and the Library's3D destination is activated.
///
/// Reads the router SOURCE (the same technique Phase 07 used): the
/// test never builds the GoRouter, it verifies the declarations that
/// produce it — so a renamed route cannot silently orphan a search
/// result or a library tile.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/features/search/domain/search_index.dart';

void main() {
  final String routerSource =
      File('lib/core/router/app_router.dart').readAsStringSync();
  final String librarySource =
      File('lib/features/library/presentation/library_screen.dart')
          .readAsStringSync();

  group('router registration', () {
    test('every Phase 08 AppRoutes constant has a matching GoRoute path',
        () {
      const List<(String, String)> pairs = <(String, String)>[
        (AppRoutes.viewer3dModel, "path: '3d-viewer/viewer'"),
        (AppRoutes.modelDetails, "path: '3d-viewer/details'"),
        (AppRoutes.drawingMeasurement, "path: 'drawing-measurement'"),
        (
          AppRoutes.toolPolygonNesting,
          "path: 'cutting-optimizer/polygon-nesting'",
        ),
      ];
      for (final (String route, String decl) in pairs) {
        expect(routerSource, contains(decl),
            reason: 'router must declare $route');
      }
      // The module route itself opens the model library (not the
      // placeholder shell).
      expect(routerSource, contains("'viewer3d' => const ModelLibraryScreen()"));
    });

    test('the named routes search navigates by are all declared', () {
      const List<String> names = <String>[
        'viewer3dModel',
        'modelDetails',
        'drawingMeasurement',
        'polygonNesting',
      ];
      for (final String n in names) {
        expect(routerSource, contains("name: '$n'"),
            reason: 'missing named route $n');
      }
      // Module routes get their names from the loop template.
      expect(routerSource, contains(r"name: 'tool-${module.id}'"));
    });

    test('imports for the Phase 08 screens exist in the router', () {
      expect(routerSource, contains('model_library_screen.dart'));
      expect(routerSource, contains('viewer_screen.dart'));
      expect(routerSource, contains('model_details_screen.dart'));
      expect(routerSource, contains('annotation_screen.dart'));
      expect(routerSource, contains('polygon_nesting_screen.dart'));
    });
  });

  group('search entries', () {
    test('Phase 08 entries exist with routes the router declares', () {
      final List<SearchEntry> phase08 = kStaticSearchEntries
          .where((SearchEntry e) =>
              e.route.contains('3d-viewer') ||
              e.route.contains('drawing-measurement') ||
              e.route.contains('polygon-nesting'))
          .toList();
      expect(phase08.length, greaterThanOrEqualTo(4),
          reason: 'library, viewer, drawing, nesting — four destinations');
      for (final SearchEntry e in phase08) {
        expect(e.title, isNotEmpty);
        expect(e.subtitle, isNotEmpty);
        expect(e.keywords, isNotEmpty);
        if (e.routeName != null && e.routeName!.startsWith('tool-')) {
          // Module destinations are named by the loop template.
          expect(routerSource, contains(r"name: 'tool-${module.id}'"));
        } else if (e.routeName != null) {
          expect(
            routerSource,
            contains("name: '${e.routeName}'"),
            reason: '${e.title} navigates by name ${e.routeName}',
          );
        }
        // Path routes must also exist as declarations. The bare module
        // path comes from _modulePath's explicit map.
        final String tail = e.route.split('/tools/').last;
        if (tail == '3d-viewer') {
          expect(routerSource, contains("return '3d-viewer';"));
        } else {
          expect(
            routerSource,
            contains("path: '$tail'"),
            reason: '${e.title} path ${e.route} not declared',
          );
        }
      }
    });

    test('search entries do not duplicate each other', () {
      final Set<String> keys = <String>{};
      for (final SearchEntry e in kStaticSearchEntries) {
        expect(keys.add('${e.title}|${e.route}'), isTrue,
            reason: 'duplicate entry ${e.title}');
      }
    });
  });

  group('library activation', () {
    test('the3D models category opens the real model library', () {
      expect(librarySource,
          contains('ModelLibraryScreen'),
          reason: 'the models destination must be activated, not a stub');
      expect(
        librarySource,
        contains('Browse licensed verified-scale models and your imports.'),
      );
      expect(
        librarySource,
        isNot(contains('Validated models arrive in Phase 08.')),
        reason: 'the Phase 08 placeholder copy must be gone',
      );
    });

    test('the cutting home links to irregular nesting', () {
      final String cutHome = File(
              'lib/features/cutting/presentation/cut_home_screen.dart')
          .readAsStringSync();
      expect(cutHome, contains('AppRoutes.toolPolygonNesting'));
      expect(cutHome, contains('Irregular nesting'));
    });
  });
}
