/// M01-D regression source; execution is reserved for the owner.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/widgets/responsive_sheet.dart';
import 'package:mwp_workshop/features/projects/presentation/projects_screen.dart';

void main() {
  for (final width in <double>[320, 360, 390, 412]) {
    for (final scale in <double>[1, 2]) {
      testWidgets('scrollable confirmation and keyboard-aware sheet $width/$scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        bool saved = false;
        double inset = 0;
        late StateSetter update;
        await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
          update = setState;
          return MaterialApp(builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              viewInsets: EdgeInsets.only(bottom: inset),
            ), child: child!), home: Scaffold(body: Builder(builder: (context) => Column(children: [
              TextButton(onPressed: () => showDialog<void>(context: context,
                builder: (_) => const DeleteProjectDialog(projectName:
                  'A very long project name with full text that must remain readable and not hide the actions')),
                child: const Text('Open dialog')),
              TextButton(onPressed: () => showModalBottomSheet<void>(context: context,
                isScrollControlled: true, builder: (context) => ResponsiveSheet(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Sheet heading'),
                    for (var i = 0; i < 8; i++) TextField(decoration: InputDecoration(labelText: 'Field $i')),
                    FilledButton(onPressed: () { saved = true; Navigator.pop(context); }, child: const Text('Save sheet')),
                  ]))), child: const Text('Open sheet')),
            ])))));
        }));
        await tester.tap(find.text('Open dialog'));
        await tester.pumpAndSettle();
        expect(find.textContaining('A very long project name'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        update(() => inset = 300);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save sheet'));
        await tester.tap(find.text('Save sheet'));
        await tester.pumpAndSettle();
        expect(saved, isTrue);
        expect(tester.takeException(), isNull);
        update(() => inset = 0);
        await tester.pumpAndSettle();
        expect(find.text('Open sheet'), findsOneWidget);
      });
      testWidgets('long dropdown value and popup entries $width/$scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        const long = 'Long component and material designation with additional specification';
        String selected = 'short';
        await tester.pumpWidget(MaterialApp(builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!), home: Scaffold(body: StatefulBuilder(builder: (context, setState) => Padding(
            padding: const EdgeInsets.all(16), child: DropdownButtonFormField<String>(
              isExpanded: true, itemHeight: null, initialValue: selected,
              items: const [DropdownMenuItem(value: 'short', child: Text('Short')),
                DropdownMenuItem(value: 'long', child: Text(long))],
              onChanged: (value) => setState(() => selected = value!),
            ))))));
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        expect(find.text(long), findsOneWidget);
        await tester.tap(find.text(long).last);
        await tester.pumpAndSettle();
        expect(selected, 'long');
        expect(find.text(long), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
