/// M01-C4 responsive regression source. Not executed in Arena.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/quotation_repository.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/cutting/application/cut_session.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/solver1d.dart';
import 'package:mwp_workshop/features/cutting/domain/solver2d.dart';
import 'package:mwp_workshop/features/cutting/presentation/compare_plans_screen.dart';
import 'package:mwp_workshop/features/cutting/presentation/cut_plan_screen.dart';
import 'package:mwp_workshop/features/cutting/presentation/one_dimensional_screen.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/projects/presentation/project_detail_screen.dart';
import 'package:mwp_workshop/features/workshop/presentation/invoice_editor_screen.dart';
import 'package:mwp_workshop/features/workshop/presentation/quote_line_editor_screen.dart';
import 'package:mwp_workshop/features/workshop/presentation/stock_edit_screen.dart';

Widget app(Widget child, double scale) => MaterialApp(
  theme: AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
  home: child,
);

Future<void> pumps(WidgetTester tester) async {
  for (int i = 0; i < 25; i++) await tester.pump(const Duration(milliseconds: 80));
}

CutJobInput job(CutMode mode) => CutJobInput(
  mode: mode, name: 'Long workshop cutting job name',
  constraints: const CutConstraints(kerfM: 0.01, minOffcutM: 0.1),
  stocks: <StockSpec>[StockSpec(id: 'stock', label: 'Long stock sheet or bar label',
    kind: mode == CutMode.cut1d ? StockKind.bar : StockKind.sheet,
    lengthM: mode == CutMode.cut1d ? 1 : 0,
    widthM: mode == CutMode.cut2d ? 1 : 0,
    heightM: mode == CutMode.cut2d ? 1 : 0)],
  pieces: <PieceSpec>[PieceSpec(id: 'piece', label: 'Long cut piece technical designation',
    lengthM: mode == CutMode.cut1d ? 0.49 : 0,
    widthM: mode == CutMode.cut2d ? 0.49 : 0,
    heightM: mode == CutMode.cut2d ? 0.49 : 0, quantity: 2)],
);

void main() {
  for (final width in <double>[320, 360, 390, 412]) {
    for (final scale in <double>[1, 2]) {
      testWidgets('cutting results and text supplement at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        for (final mode in <CutMode>[CutMode.cut1d, CutMode.cut2d]) {
          final input = job(mode);
          final strategy = mode == CutMode.cut1d ? 'ffd' : 'guillotine-bssf';
          final plan = mode == CutMode.cut1d
              ? solve1d(input, strategy: strategy)! : solve2d(input, strategy: strategy)!;
          final container = ProviderContainer();
          container.read(cutSessionProvider.notifier).attachSaved(
            input: input, outcome: plan, strategy: strategy, jobId: 'job', planId: 'plan');
          expect(container.read(cutSessionProvider).outcome!.refusal, isNull);
          await tester.pumpWidget(UncontrolledProviderScope(container: container,
            child: app(mode == CutMode.cut1d ? const OneDimensionalScreen() : const CutPlanScreen(), scale)));
          await tester.pump();
          final details = find.byKey(const Key('cut-layout-details'));
          await tester.ensureVisible(details);
          await tester.tap(details);
          await pumps(tester);
          expect(find.text('Long cut piece technical designation'), findsWidgets);
          expect(find.textContaining('Placement bounds:'), findsWidgets);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          container.dispose();
        }
      });

      testWidgets('plan comparison selectors at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.read(cutSessionProvider.notifier).attachInput(job(CutMode.cut2d));
        await tester.pumpWidget(UncontrolledProviderScope(container: container,
          child: app(const ComparePlansScreen(), scale)));
        await tester.pump();
        expect(find.text('Candidate A'), findsOneWidget);
        expect(find.text('Candidate B'), findsOneWidget);
        expect(find.text('Run both strategies'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('project, stock and quote line fields at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final project = Project(id: 'p', name: 'Long customer workshop project with descriptive technical name',
          createdAt: DateTime(2026), updatedAt: DateTime(2026));
        await tester.pumpWidget(ProviderScope(overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          projectByIdProvider('p').overrideWith((Ref ref) => Stream<Project?>.value(project)),
        ], child: app(const Scaffold(body: ProjectDetailScreen(projectId: 'p')), scale)));
        await pumps(tester);
        expect(find.text(project.name), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(ProviderScope(overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
        ], child: app(const StockEditScreen(), scale)));
        await pumps(tester);
        await tester.ensureVisible(find.text('Low-stock threshold'));
        expect(find.text('Unit'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(ProviderScope(overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
        ], child: app(const QuoteLineEditorScreen(quotationId: 'draft'), scale)));
        await tester.pump();
        await tester.ensureVisible(find.text('Unit price *'));
        final priceGroup = find.ancestor(of: find.text('Unit price *'), matching: find.byType(Column)).first;
        final price = find.descendant(of: priceGroup, matching: find.byType(TextField)).first;
        await tester.enterText(price, '123456789012.34');
        expect(tester.widget<TextField>(price).controller!.text, '123456789012.34');
        expect(tester.getSize(price).width, greaterThan(180));
        expect(tester.takeException(), isNull);
      });

      testWidgets('invoice large amount and date controls at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = DriftQuotationRepository(db, DriftSettingsRepository(db));
        final invoice = await repo.createStandalone(kind: 'invoice', amountMinor: 12345678901234,
          currency: 'PKR', issuedDate: DateTime(2026, 1, 1));
        await tester.pumpWidget(ProviderScope(overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          quotationRepositoryProvider.overrideWithValue(repo),
        ], child: app(InvoiceEditorScreen(invoiceId: invoice.id), scale)));
        await pumps(tester);
        expect(find.text('Invoice / receipt record'), findsOneWidget);
        expect(find.text('123456789012.34'), findsOneWidget);
        await tester.ensureVisible(find.text('Due date'));
        expect(find.text('Due date'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
