/// Machine Doctor navigation: the hub's three approved destinations are
/// wired to real screens through named routes, and the route constants
/// the router registers match the addresses the screens push.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/fault_tree_screen.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/inspection_screen.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/machine_doctor_hub_screen.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/machine_list_screen.dart';

GoRouter _router() => GoRouter(
      initialLocation: '/',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          name: 'machineDoctor',
          builder: (BuildContext context, GoRouterState state) =>
              const MachineDoctorHubScreen(),
        ),
        GoRoute(
          path: '/tools/machine-doctor/fault-tree',
          name: 'faultTree',
          builder: (BuildContext context, GoRouterState state) =>
              const FaultTreeScreen(),
        ),
        GoRoute(
          path: '/tools/machine-doctor/inspection',
          name: 'inspection',
          builder: (BuildContext context, GoRouterState state) =>
              const InspectionScreen(),
        ),
        GoRoute(
          path: '/tools/machine-doctor/machines',
          name: 'machineList',
          builder: (BuildContext context, GoRouterState state) =>
              const MachineListScreen(),
        ),
      ],
    );

Widget _app() {
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return ProviderScope(
    overrides: <Override>[
      appDatabaseProvider.overrideWithValue(db),
    ],
    child: MaterialApp.router(routerConfig: _router()),
  );
}

void main() {
  group('machine doctor navigation', () {
    testWidgets('hub shows the approved composition', (WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Machine Doctor'), findsOneWidget);
      expect(
        find.text('Diagnose faults and get practical solutions'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('machine-doctor-hero')), findsOneWidget);
      expect(find.text('Symptom Check'), findsOneWidget);
      expect(find.text('Component Inspection'), findsOneWidget);
      expect(find.text('Maintenance Guide'), findsOneWidget);
      // The safety line from the reference sheet, no verdict language.
      expect(find.textContaining('no diagnostic verdict'), findsOneWidget);
      expect(find.textContaining('confidence'), findsNothing);
    });

    testWidgets('Symptom Check opens the fault tree runner',
        (WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub-symptom-check')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('fault-tree-safety')), findsOneWidget);
      expect(find.text('What is the problem?'), findsOneWidget);
    });

    testWidgets('Component Inspection opens the checklist picker',
        (WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub-component-inspection')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('checklist-bearing.external')),
          findsOneWidget);
      expect(find.text('Reviewed checklist'), findsOneWidget);
    });

    testWidgets('Maintenance Guide opens the equipment list',
        (WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub-maintenance-guide')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('machine-search')), findsOneWidget);
      expect(find.text('No machines yet'), findsOneWidget);
    });

    test('route constants match the addresses the screens push', () {
      expect(AppRoutes.machineDoctor, '/tools/machine-doctor');
      expect(AppRoutes.machineList, '/tools/machine-doctor/machines');
      expect(AppRoutes.faultTree, '/tools/machine-doctor/fault-tree');
      expect(AppRoutes.serviceLog, '/tools/machine-doctor/service-log');
      expect(AppRoutes.inspection, '/tools/machine-doctor/inspection');
      expect(AppRoutes.reminders, '/tools/machine-doctor/reminders');
      expect(AppRoutes.errorCodes, '/tools/machine-doctor/error-codes');
      expect(AppRoutes.serviceHistory,
          '/tools/machine-doctor/service-history');
      expect(AppRoutes.nameplate, '/tools/machine-doctor/nameplate');
      expect(AppRoutes.machineScan, '/tools/machine-doctor/scan');
      expect(AppRoutes.diagnose, '/diagnose');
    });
  });
}
