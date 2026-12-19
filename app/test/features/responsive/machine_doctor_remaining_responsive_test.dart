/// M01-C5 source regression coverage. Owner must execute on the Flutter SDK.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/annotation/presentation/annotation_screen.dart';
import 'package:mwp_workshop/features/library/presentation/library_screen.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/fault_tree_screen.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/machine_doctor_hub_screen.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/machine_form_screen.dart';
import 'package:mwp_workshop/features/search/presentation/global_search_screen.dart';
import 'package:mwp_workshop/features/settings/presentation/settings_screen.dart';

void main() {
  for (final width in <double>[320, 360, 390, 412]) {
    for (final scale in <double>[1, 2]) {
      testWidgets('Machine Doctor, safety, form and remaining screens $width/$scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        Future<void> show(Widget screen) async {
          await tester.pumpWidget(ProviderScope(
            overrides: <Override>[appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: screen,
            ),
          ));
          for (var i = 0; i < 15; i++) {
            await tester.pump(const Duration(milliseconds: 80));
          }
        }
        await show(const MachineDoctorHubScreen());
        await tester.ensureVisible(find.byKey(const Key('hub-component-inspection')));
        expect(find.text('Component Inspection'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await show(const FaultTreeScreen());
        expect(find.byKey(const Key('fault-tree-safety')), findsOneWidget);
        expect(find.textContaining('Isolate hazardous energy'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await show(const MachineFormScreen());
        expect(find.text('Asset ID (encoded on the QR label) — required'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('machine-field-family')));
        expect(find.text('Equipment family — required'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await show(const SettingsScreen());
        expect(find.text('Settings'), findsWidgets);
        expect(tester.takeException(), isNull);
        await show(const LibraryScreen());
        expect(find.text('Library'), findsWidgets);
        expect(tester.takeException(), isNull);
        await show(const GlobalSearchScreen(initialQuery: 'a very long equipment query that does not exist'));
        expect(find.byType(TextField), findsWidgets);
        expect(tester.takeException(), isNull);
        await show(const AnnotationScreen());
        expect(find.byKey(const ValueKey<String>('annotation.import')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('annotation.export')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
