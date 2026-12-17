import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/workshop/domain/workshop_profile.dart';

import 'project_metadata_fake.dart';
import 'workshop_profile_fake.dart';

class _ProfileStore with WorkshopProfileFake {}

class _ProjectStore with ProjectMetadataFake, ListProjectMetadataFake {
  @override
  final List<Project> fakeProjectList = <Project>[];
}

void main() {
  test('profile saves preserve sequences and numbering uses saved prefixes', () async {
    final store = _ProfileStore();
    await store.saveWorkshopProfile(const WorkshopProfile(name: 'Shop', quotePrefix: 'EST'));
    expect(await store.issueDocumentNumber(DocumentKind.quotation), 'EST-0001');
    expect(await store.issueDocumentNumber(DocumentKind.invoice), 'INV-0001');
    await store.saveWorkshopProfile(const WorkshopProfile(name: 'Updated', quotePrefix: 'Q'));
    final profile = await store.watchWorkshopProfile().first;
    expect(profile.name, 'Updated');
    expect(profile.quoteSeq, 1);
    expect(profile.invoiceSeq, 1);
    expect(await store.issueDocumentNumber(DocumentKind.quotation), 'Q-0002');
  });

  test('project updates, duplicate, conflicts and reopen retain metadata', () async {
    final store = _ProjectStore();
    final now = DateTime.utc(2026, 1, 1);
    store.putFakeProject(Project(id: 'a', name: 'Original', createdAt: now, updatedAt: now));
    store.putFakeProject(Project(id: 'b', name: 'Other', createdAt: now, updatedAt: now, jobNumber: 'J-1'));
    await store.updateMetadata('a', name: ' Edited ', jobNumber: 'J-2',
        customerId: 'customer', status: 'active', priority: 'high', notes: ' note ');
    final edited = store.fakeProjectList.first;
    expect(edited.name, 'Edited');
    expect(edited.jobNumber, 'J-2');
    expect(edited.notes, 'note');
    await expectLater(
      store.updateMetadata('a', name: 'Edited', jobNumber: 'J-1', status: 'active', priority: 'high'),
      throwsA(isA<ProjectWriteConflict>()),
    );
    final copy = await store.duplicate(edited);
    expect(copy.id, isNot(edited.id));
    expect(copy.jobNumber, isNull);
    expect(copy.status, 'draft');
    expect(copy.customerId, 'customer');
    expect(copy.priority, 'high');
    store.putFakeProject(edited.copyWith(deletedAt: now));
    expect((await store.fakeProjectStream().first).any((p) => p.id == 'a'), isFalse);
    await store.reopen('a');
    expect((await store.fakeProjectStream().first).any((p) => p.id == 'a'), isTrue);
  });
}
