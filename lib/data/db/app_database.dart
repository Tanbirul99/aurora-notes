import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

/// Local, offline SQLite database.
@DriftDatabase(tables: [Notes, ChecklistItems, Labels, NoteLabelLinks, Attachments])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedWelcomeContent();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// First launch only: starter labels and two notes that teach the gestures.
  Future<void> _seedWelcomeContent() async {
    final ideas = await into(labels).insert(LabelsCompanion.insert(name: 'Ideas', tint: const Value(NoteTint.green)));
    await into(labels).insert(LabelsCompanion.insert(name: 'Work', tint: const Value(NoteTint.blue)));
    await into(labels).insert(LabelsCompanion.insert(name: 'Personal', tint: const Value(NoteTint.purple)));

    final now = DateTime.now().millisecondsSinceEpoch.toDouble();
    await into(notes).insert(
      NotesCompanion.insert(
        title: const Value('Welcome to Aurora'),
        body: const Value(
          'Tap + to write a note. Hold + for a checklist.\n'
          'Swipe a note sideways to archive it.\n'
          'Hold a note to select several at once.\n'
          'Tap the moon to switch between night and day.',
        ),
        tint: const Value(NoteTint.green),
        isPinned: const Value(true),
        sortOrder: Value(-now - 2),
      ),
    );
    final checklist = await into(notes).insert(
      NotesCompanion.insert(
        title: const Value('Try Aurora Notes'),
        kind: const Value(NoteKind.checklist),
        tint: const Value(NoteTint.blue),
        sortOrder: Value(-now - 1),
      ),
    );
    const steps = [
      ('Open this note', true),
      ('Tick an item', false),
      ('Drag the handle to reorder items', false),
      ('Set a reminder with the bell', false),
      ('Give a note a colour with the palette', false),
    ];
    for (var i = 0; i < steps.length; i++) {
      await into(checklistItems).insert(
        ChecklistItemsCompanion.insert(
          noteId: checklist,
          content: Value(steps[i].$1),
          isChecked: Value(steps[i].$2),
          sortOrder: Value(i.toDouble()),
        ),
      );
    }
    await into(noteLabelLinks).insert(NoteLabelLinksCompanion.insert(noteId: checklist, labelId: ideas));
  }

  static QueryExecutor _open() => driftDatabase(
    name: 'aurora_notes',
    // Only used by the browser preview build.
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );
}
