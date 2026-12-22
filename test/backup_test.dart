import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:aurora_notes/core/services/attachment_service.dart';
import 'package:aurora_notes/data/backup_service.dart';
import 'package:aurora_notes/data/db/app_database.dart';
import 'package:aurora_notes/data/notes_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tmp;
  late AppDatabase dbA, dbB;
  late BackupService a, b;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('aurora_backup_test');
    dbA = AppDatabase(NativeDatabase.memory());
    dbB = AppDatabase(NativeDatabase.memory());
    a = BackupService(NotesRepository(dbA), AttachmentService(directory: () async => Directory('${tmp.path}/a')));
    b = BackupService(NotesRepository(dbB), AttachmentService(directory: () async => Directory('${tmp.path}/b')));
  });

  tearDown(() async {
    await dbA.close();
    await dbB.close();
    await tmp.delete(recursive: true);
  });

  Future<int> makeRichNote() async {
    final repo = a.repo;
    final id = await repo.createNote(kind: NoteKind.checklist);
    await repo.saveContent(
      id,
      title: 'Trip',
      body: '',
      kind: NoteKind.checklist,
      items: const [ChecklistDraft('Passport', checked: true), ChecklistDraft('Charger')],
    );
    await repo.setTint([id], NoteTint.purple);
    await repo.setArchived([id], true);
    final travel = await repo.createLabel('Travel', NoteTint.green);
    await repo.setNoteLabel(id, travel, true);
    final photo = await a.files.saveBytes(Uint8List.fromList([1, 2, 3, 4]), ext: '.png');
    await repo.addImage(id, photo!);
    return id;
  }

  test('a backup restores notes, checklist, labels and photos on another phone', () async {
    await makeRichNote();
    final trashed = await a.repo.createNote();
    await a.repo.saveContent(trashed, title: 'Old', body: 'x', kind: NoteKind.text, items: const []);
    await a.repo.moveToTrash([trashed]);

    final bytes = await a.export();
    final summary = b.inspect(bytes);
    expect(summary.notes, 3); // two welcome notes + Trip; trash left out
    expect(summary.photos, 1);

    final result = await b.restore(bytes);
    expect(result.added, 1); // the welcome notes already exist on B
    expect(result.skipped, 2);
    expect(result.labelsAdded, 1);

    final trip = (await b.repo.loadAll()).singleWhere((d) => d.note.title == 'Trip');
    expect(trip.note.tint, NoteTint.purple);
    expect(trip.note.isArchived, isTrue);
    expect([for (final i in trip.items) (i.content, i.isChecked)], [('Passport', true), ('Charger', false)]);
    expect(trip.labels.single.name, 'Travel');
    expect(await File(trip.images.single.path).readAsBytes(), [1, 2, 3, 4]);
    expect((await b.repo.loadAll()).any((d) => d.note.title == 'Old'), isFalse);
  });

  test('restoring the same backup twice adds nothing new', () async {
    await makeRichNote();
    final bytes = await a.export();
    await b.restore(bytes);
    final again = await b.restore(bytes);
    expect(again.added, 0);
    expect(again.labelsAdded, 0);
  });

  test('restoring brings back a note that was moved to trash', () async {
    final id = await makeRichNote();
    final bytes = await a.export();
    await a.repo.moveToTrash([id]);

    final result = await a.restore(bytes);
    expect(result.added, 1);
    expect(result.skipped, 2); // the welcome notes are still there
    final trips = (await a.repo.loadAll()).where((d) => d.note.title == 'Trip' && !d.inTrash);
    expect(trips.single.items.length, 2);
    expect(trips.single.images.length, 1);
  });

  test('rejects files that are not backups, or from a newer app', () {
    expect(() => b.inspect(Uint8List.fromList(utf8.encode('hello'))), throwsA(isA<BackupFormatException>()));
    final future = utf8.encode(jsonEncode({'format': BackupService.format, 'version': 99, 'notes': []}));
    expect(() => b.inspect(Uint8List.fromList(future)), throwsA(isA<BackupFormatException>()));
  });
}
