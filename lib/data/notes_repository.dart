import 'package:drift/drift.dart';

import 'db/app_database.dart';

/// A note with everything shown alongside it.
class NoteDetails {
  const NoteDetails({
    required this.note,
    this.items = const [],
    this.labels = const [],
    this.images = const [],
  });

  final Note note;

  /// Checklist items, in their saved order.
  final List<ChecklistItem> items;
  final List<NoteLabel> labels;
  final List<Attachment> images;

  int get id => note.id;
  bool get inTrash => note.deletedAt != null;
  bool get isChecklist => note.kind == NoteKind.checklist;

  bool get isEmpty =>
      note.title.trim().isEmpty &&
      note.body.trim().isEmpty &&
      items.every((i) => i.content.trim().isEmpty) &&
      images.isEmpty;

  /// Case-insensitive match against title, body and checklist items.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return note.title.toLowerCase().contains(q) ||
        note.body.toLowerCase().contains(q) ||
        items.any((i) => i.content.toLowerCase().contains(q)) ||
        labels.any((l) => l.name.toLowerCase().contains(q));
  }
}

/// A checklist row as the editor holds it, before saving.
class ChecklistDraft {
  const ChecklistDraft(this.content, {this.checked = false});
  final String content;
  final bool checked;
}

class NotesRepository {
  NotesRepository(this.db);

  final AppDatabase db;

  static const trashRetention = Duration(days: 7);

  // ---------------------------------------------------------------- reading

  /// Every note (including archived and trashed) with its details. Emits
  /// again whenever any notes-related table changes. Personal note
  /// collections are small, so the UI filters in memory.
  Stream<List<NoteDetails>> watchAll() async* {
    yield await loadAll();
    await for (final _ in db.tableUpdates(
      TableUpdateQuery.onAllTables([
        db.notes,
        db.checklistItems,
        db.labels,
        db.noteLabelLinks,
        db.attachments,
      ]),
    )) {
      yield await loadAll();
    }
  }

  Future<List<NoteDetails>> loadAll() async {
    final notes = await (db.select(db.notes)
          ..orderBy([(n) => OrderingTerm.asc(n.sortOrder), (n) => OrderingTerm.desc(n.createdAt)]))
        .get();
    final items = await (db.select(db.checklistItems)..orderBy([(i) => OrderingTerm.asc(i.sortOrder)])).get();
    final labels = {for (final l in await db.select(db.labels).get()) l.id: l};
    final links = await db.select(db.noteLabelLinks).get();
    final images = await (db.select(db.attachments)..orderBy([(a) => OrderingTerm.asc(a.createdAt)])).get();

    final itemsBy = <int, List<ChecklistItem>>{};
    for (final i in items) {
      (itemsBy[i.noteId] ??= []).add(i);
    }
    final labelsBy = <int, List<NoteLabel>>{};
    for (final l in links) {
      final label = labels[l.labelId];
      if (label != null) (labelsBy[l.noteId] ??= []).add(label);
    }
    for (final list in labelsBy.values) {
      list.sort((a, b) => a.name.compareTo(b.name));
    }
    final imagesBy = <int, List<Attachment>>{};
    for (final a in images) {
      (imagesBy[a.noteId] ??= []).add(a);
    }
    return [
      for (final n in notes)
        NoteDetails(
          note: n,
          items: itemsBy[n.id] ?? const [],
          labels: labelsBy[n.id] ?? const [],
          images: imagesBy[n.id] ?? const [],
        ),
    ];
  }

  Future<NoteDetails?> load(int id) async {
    final note = await (db.select(db.notes)..where((n) => n.id.equals(id))).getSingleOrNull();
    if (note == null) return null;
    final items = await (db.select(db.checklistItems)
          ..where((i) => i.noteId.equals(id))
          ..orderBy([(i) => OrderingTerm.asc(i.sortOrder)]))
        .get();
    final labelRows = await (db.select(db.labels).join([
      innerJoin(db.noteLabelLinks, db.noteLabelLinks.labelId.equalsExp(db.labels.id)),
    ])..where(db.noteLabelLinks.noteId.equals(id))).map((r) => r.readTable(db.labels)).get();
    final images = await (db.select(db.attachments)
          ..where((a) => a.noteId.equals(id))
          ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
        .get();
    return NoteDetails(note: note, items: items, labels: labelRows, images: images);
  }

  Stream<List<NoteLabel>> watchLabels() =>
      (db.select(db.labels)..orderBy([(l) => OrderingTerm.asc(l.name)])).watch();

  // ---------------------------------------------------------------- notes

  /// Creates an empty note at the top of the list and returns its id.
  Future<int> createNote({NoteKind kind = NoteKind.text, int? labelId}) {
    return db.transaction(() async {
      final id = await db.into(db.notes).insert(
        NotesCompanion.insert(
          kind: Value(kind),
          sortOrder: Value(-DateTime.now().millisecondsSinceEpoch.toDouble()),
        ),
      );
      if (kind == NoteKind.checklist) {
        await db.into(db.checklistItems).insert(ChecklistItemsCompanion.insert(noteId: id));
      }
      if (labelId != null) {
        await db.into(db.noteLabelLinks).insert(NoteLabelLinksCompanion.insert(noteId: id, labelId: labelId));
      }
      return id;
    });
  }

  /// Saves the editable content of a note. Checklist rows are replaced as a
  /// whole, in the given order.
  Future<void> saveContent(
    int id, {
    required String title,
    required String body,
    required NoteKind kind,
    required List<ChecklistDraft> items,
  }) {
    return db.transaction(() async {
      await (db.update(db.notes)..where((n) => n.id.equals(id))).write(
        NotesCompanion(
          title: Value(title),
          body: Value(body),
          kind: Value(kind),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await (db.delete(db.checklistItems)..where((i) => i.noteId.equals(id))).go();
      for (var i = 0; i < items.length; i++) {
        await db.into(db.checklistItems).insert(
          ChecklistItemsCompanion.insert(
            noteId: id,
            content: Value(items[i].content),
            isChecked: Value(items[i].checked),
            sortOrder: Value(i.toDouble()),
          ),
        );
      }
    });
  }

  Future<void> _updateMany(Iterable<int> ids, NotesCompanion values) =>
      (db.update(db.notes)..where((n) => n.id.isIn(ids))).write(values);

  Future<void> setPinned(Iterable<int> ids, bool pinned) =>
      _updateMany(ids, NotesCompanion(isPinned: Value(pinned)));

  Future<void> setTint(Iterable<int> ids, NoteTint tint) =>
      _updateMany(ids, NotesCompanion(tint: Value(tint)));

  /// Archiving also unpins, like Keep.
  Future<void> setArchived(Iterable<int> ids, bool archived) => _updateMany(
    ids,
    archived
        ? const NotesCompanion(isArchived: Value(true), isPinned: Value(false))
        : const NotesCompanion(isArchived: Value(false)),
  );

  Future<void> moveToTrash(Iterable<int> ids) => _updateMany(
    ids,
    NotesCompanion(deletedAt: Value(DateTime.now()), isPinned: const Value(false)),
  );

  Future<void> restore(Iterable<int> ids) =>
      _updateMany(ids, const NotesCompanion(deletedAt: Value(null)));

  Future<void> setReminder(int id, DateTime? when) =>
      _updateMany([id], NotesCompanion(reminderAt: Value(when)));

  /// Puts notes back exactly as they were (used by "Undo").
  Future<void> restoreSnapshot(List<Note> notes) => db.batch((b) {
    for (final n in notes) {
      b.replace(db.notes, n);
    }
  });

  /// Deletes notes for good. Returns their image paths so the caller can
  /// remove the files.
  Future<List<String>> deleteForever(Iterable<int> ids) {
    return db.transaction(() async {
      final paths = await (db.select(db.attachments)..where((a) => a.noteId.isIn(ids)))
          .map((a) => a.path)
          .get();
      await (db.delete(db.notes)..where((n) => n.id.isIn(ids))).go();
      return paths;
    });
  }

  Future<List<int>> trashedIds({Duration? olderThan}) async {
    final q = db.select(db.notes)..where((n) => n.deletedAt.isNotNull());
    if (olderThan != null) {
      final cutoff = DateTime.now().subtract(olderThan);
      q.where((n) => n.deletedAt.isSmallerThanValue(cutoff));
    }
    return q.map((n) => n.id).get();
  }

  /// Notes with a reminder still in the future (not trashed).
  Future<List<Note>> upcomingReminders() {
    final now = DateTime.now();
    return (db.select(db.notes)
          ..where((n) => n.reminderAt.isBiggerThanValue(now) & n.deletedAt.isNull()))
        .get();
  }

  // ---------------------------------------------------------------- labels

  Future<int> createLabel(String name, NoteTint tint) =>
      db.into(db.labels).insert(LabelsCompanion.insert(name: name.trim(), tint: Value(tint)));

  Future<void> renameLabel(int id, String name) =>
      (db.update(db.labels)..where((l) => l.id.equals(id))).write(LabelsCompanion(name: Value(name.trim())));

  Future<void> setLabelTint(int id, NoteTint tint) =>
      (db.update(db.labels)..where((l) => l.id.equals(id))).write(LabelsCompanion(tint: Value(tint)));

  Future<void> deleteLabel(int id) => (db.delete(db.labels)..where((l) => l.id.equals(id))).go();

  Future<void> setNoteLabel(int noteId, int labelId, bool on) async {
    if (on) {
      await db.into(db.noteLabelLinks).insert(
        NoteLabelLinksCompanion.insert(noteId: noteId, labelId: labelId),
        mode: InsertMode.insertOrIgnore,
      );
    } else {
      await (db.delete(db.noteLabelLinks)
            ..where((l) => l.noteId.equals(noteId) & l.labelId.equals(labelId)))
          .go();
    }
  }

  // ---------------------------------------------------------------- images

  Future<int> addImage(int noteId, String path) => db.into(db.attachments).insert(
    AttachmentsCompanion.insert(noteId: noteId, path: path),
  );

  Future<void> removeImage(int attachmentId) =>
      (db.delete(db.attachments)..where((a) => a.id.equals(attachmentId))).go();
}
