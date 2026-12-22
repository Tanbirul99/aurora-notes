import 'package:drift/drift.dart' show Value;

import '../core/services/attachment_service.dart';
import '../core/services/reminder_service.dart';
import 'db/app_database.dart';
import 'notes_repository.dart';

typedef UndoAction = Future<void> Function();

/// User-level note operations. Keeps the database, scheduled reminders and
/// image files in step, and hands back an undo for anything reversible.
class NoteActions {
  NoteActions(this.repo, this.reminders, this.files);

  final NotesRepository repo;
  final ReminderService reminders;
  final AttachmentService files;

  Future<List<Note>> _snapshot(Iterable<int> ids) =>
      (repo.db.select(repo.db.notes)..where((n) => n.id.isIn(ids))).get();

  Future<UndoAction> _withUndo(Iterable<int> ids, Future<void> Function() change) async {
    final before = await _snapshot(ids);
    await change();
    return () async {
      await repo.restoreSnapshot(before);
      await _reschedule(before);
    };
  }

  Future<UndoAction> setPinned(Iterable<int> ids, bool pinned) =>
      _withUndo(ids, () => repo.setPinned(ids, pinned));

  Future<UndoAction> setTint(Iterable<int> ids, NoteTint tint) =>
      _withUndo(ids, () => repo.setTint(ids, tint));

  Future<UndoAction> setArchived(Iterable<int> ids, bool archived) =>
      _withUndo(ids, () => repo.setArchived(ids, archived));

  Future<UndoAction> moveToTrash(Iterable<int> ids) => _withUndo(ids, () async {
    await repo.moveToTrash(ids);
    for (final id in ids) {
      await reminders.cancel(id);
    }
  });

  Future<UndoAction> restoreFromTrash(Iterable<int> ids) => _withUndo(ids, () async {
    await repo.restore(ids);
    await _reschedule(await _snapshot(ids));
  });

  /// Permanent: removes the notes, their images and reminders.
  Future<void> deleteForever(Iterable<int> ids) async {
    final list = ids.toList();
    if (list.isEmpty) return;
    for (final id in list) {
      await reminders.cancel(id);
    }
    final paths = await repo.deleteForever(list);
    await files.deleteFiles(paths);
  }

  Future<void> emptyTrash() async => deleteForever(await repo.trashedIds());

  /// Runs at start-up: trash older than 7 days is deleted.
  Future<void> purgeExpiredTrash() async =>
      deleteForever(await repo.trashedIds(olderThan: NotesRepository.trashRetention));

  /// Runs at start-up: blank notes left behind if the app closed while a
  /// new note was still empty.
  Future<void> purgeAbandonedDrafts() async {
    final all = await repo.loadAll();
    await deleteForever([for (final d in all) if (!d.inTrash && d.isEmpty) d.id]);
  }

  Future<void> setReminder(NoteDetails details, DateTime? when) async {
    await repo.setReminder(details.id, when);
    if (when == null) {
      await reminders.cancel(details.id);
    } else {
      await reminders.schedule(
        noteId: details.id,
        when: when,
        title: details.note.title,
        body: reminderBody(details),
      );
    }
  }

  /// Makes sure every future reminder is scheduled (after updates, restores
  /// or a reinstall).
  Future<void> resyncReminders() async {
    for (final note in await repo.upcomingReminders()) {
      final details = await repo.load(note.id);
      if (details == null) continue;
      await reminders.schedule(
        noteId: note.id,
        when: note.reminderAt!,
        title: note.title,
        body: reminderBody(details),
      );
    }
  }

  Future<void> _reschedule(List<Note> notes) async {
    for (final n in notes) {
      final when = n.reminderAt;
      if (n.deletedAt != null || when == null || !when.isAfter(DateTime.now())) {
        await reminders.cancel(n.id);
      } else {
        final details = await repo.load(n.id);
        await reminders.schedule(
          noteId: n.id,
          when: when,
          title: n.title,
          body: details == null ? '' : reminderBody(details),
        );
      }
    }
  }

  /// Notification text: the first line of the note, or open checklist items.
  static String reminderBody(NoteDetails d) {
    if (d.isChecklist) {
      final open = d.items.where((i) => !i.isChecked && i.content.trim().isNotEmpty).toList();
      if (open.isEmpty) return 'All items done';
      final first = open.take(3).map((i) => '• ${i.content.trim()}').join('\n');
      return open.length > 3 ? '$first\n+${open.length - 3} more' : first;
    }
    final body = d.note.body.trim();
    if (body.isEmpty) return 'Tap to open your note';
    return body.length > 140 ? '${body.substring(0, 140)}…' : body;
  }

  /// Copies a note (content, tint, labels; not images or reminder).
  Future<int> duplicate(NoteDetails d) async {
    final id = await repo.createNote(kind: d.note.kind);
    await repo.saveContent(
      id,
      title: d.note.title,
      body: d.note.body,
      kind: d.note.kind,
      items: [for (final i in d.items) ChecklistDraft(i.content, checked: i.isChecked)],
    );
    await repo.setTint([id], d.note.tint);
    for (final l in d.labels) {
      await repo.setNoteLabel(id, l.id, true);
    }
    await (repo.db.update(repo.db.notes)..where((n) => n.id.equals(id)))
        .write(NotesCompanion(isArchived: Value(d.note.isArchived)));
    return id;
  }
}
