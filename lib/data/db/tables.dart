import 'package:drift/drift.dart';

/// Note glass tint. Stored as its index, so never reorder these.
enum NoteTint { none, green, blue, purple }

/// Plain text note or checklist note. Stored as its index.
enum NoteKind { text, checklist }

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  IntColumn get kind => intEnum<NoteKind>().withDefault(const Constant(0))();
  IntColumn get tint => intEnum<NoteTint>().withDefault(const Constant(0))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Set when moved to trash; trash empties notes older than 7 days.
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get reminderAt => dateTime().nullable()();

  /// Manual ordering within a section (lower first).
  RealColumn get sortOrder => real().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class ChecklistItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer().references(Notes, #id, onDelete: KeyAction.cascade)();
  TextColumn get content => text().withDefault(const Constant(''))();
  BoolColumn get isChecked => boolean().withDefault(const Constant(false))();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();
}

@DataClassName('NoteLabel')
class Labels extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40).unique()();
  IntColumn get tint => intEnum<NoteTint>().withDefault(const Constant(2))();
}

class NoteLabelLinks extends Table {
  IntColumn get noteId => integer().references(Notes, #id, onDelete: KeyAction.cascade)();
  IntColumn get labelId => integer().references(Labels, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column<Object>> get primaryKey => {noteId, labelId};
}

class Attachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer().references(Notes, #id, onDelete: KeyAction.cascade)();

  /// File path inside the app's private storage.
  TextColumn get path => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
