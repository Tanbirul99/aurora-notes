import 'package:aurora_notes/data/db/app_database.dart';
import 'package:aurora_notes/data/notes_repository.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late NotesRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = NotesRepository(db);
  });
  tearDown(() => db.close());

  test('a fresh database has the welcome notes and starter labels', () async {
    final all = await repo.loadAll();
    expect(all.map((n) => n.note.title), containsAll(['Welcome to Aurora', 'Try Aurora Notes']));
    final checklist = all.firstWhere((n) => n.isChecklist);
    expect(checklist.items, hasLength(5));
    expect(checklist.items.first.isChecked, isTrue);
    expect(checklist.labels.single.name, 'Ideas');
    final labels = await repo.watchLabels().first;
    expect(labels.map((l) => l.name), ['Ideas', 'Personal', 'Work']);
  });

  test('new notes sort first and checklist order is saved', () async {
    final id = await repo.createNote();
    await repo.saveContent(
      id,
      title: 'Shopping',
      body: '',
      kind: NoteKind.checklist,
      items: const [ChecklistDraft('Milk'), ChecklistDraft('Eggs', checked: true), ChecklistDraft('Tea')],
    );
    final all = await repo.loadAll();
    expect(all.first.id, id);
    expect(all.first.items.map((i) => i.content), ['Milk', 'Eggs', 'Tea']);
    expect(all.first.items[1].isChecked, isTrue);
  });

  test('archiving unpins; trash and restore round-trip', () async {
    final id = await repo.createNote();
    await repo.setPinned([id], true);
    await repo.setArchived([id], true);
    var n = (await repo.load(id))!.note;
    expect(n.isArchived, isTrue);
    expect(n.isPinned, isFalse);

    await repo.moveToTrash([id]);
    expect((await repo.load(id))!.inTrash, isTrue);
    await repo.restore([id]);
    n = (await repo.load(id))!.note;
    expect(n.deletedAt, isNull);
    expect(n.isArchived, isTrue);
  });

  test('only trash older than 7 days is selected for purging', () async {
    final fresh = await repo.createNote();
    final old = await repo.createNote();
    await repo.moveToTrash([fresh, old]);
    await (db.update(db.notes)..where((n) => n.id.equals(old)))
        .write(NotesCompanion(deletedAt: Value(DateTime.now().subtract(const Duration(days: 8)))));
    expect(await repo.trashedIds(olderThan: NotesRepository.trashRetention), [old]);
    expect((await repo.trashedIds()).toSet(), {fresh, old});
  });

  test('deleting forever removes items, labels and returns image paths', () async {
    final id = await repo.createNote(kind: NoteKind.checklist, labelId: 1);
    await repo.addImage(id, '/tmp/a.jpg');
    final paths = await repo.deleteForever([id]);
    expect(paths, ['/tmp/a.jpg']);
    expect(await repo.load(id), isNull);
    expect(await (db.select(db.checklistItems)..where((i) => i.noteId.equals(id))).get(), isEmpty);
    expect(await (db.select(db.noteLabelLinks)..where((l) => l.noteId.equals(id))).get(), isEmpty);
  });

  test('search matches title, body, checklist items and labels', () async {
    final all = await repo.loadAll();
    final checklist = all.firstWhere((n) => n.isChecklist);
    expect(checklist.matches('reorder'), isTrue);
    expect(checklist.matches('ideas'), isTrue);
    expect(checklist.matches('TRY aurora'), isTrue);
    expect(checklist.matches('nothing like this'), isFalse);
  });

  test('restoreSnapshot undoes pin and tint changes', () async {
    final id = await repo.createNote();
    final before = (await repo.load(id))!.note;
    await repo.setPinned([id], true);
    await repo.setTint([id], NoteTint.purple);
    await repo.restoreSnapshot([before]);
    final after = (await repo.load(id))!.note;
    expect(after.isPinned, isFalse);
    expect(after.tint, NoteTint.none);
  });
}
