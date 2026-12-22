import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/attachment_service.dart';
import '../core/services/reminder_service.dart';
import 'backup_service.dart';
import 'db/app_database.dart';
import 'note_actions.dart';
import 'notes_repository.dart';

/// Opened in `main()` and overridden there (tests pass an in-memory one).
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// Initialised in `main()` and overridden there.
final reminderServiceProvider = Provider<ReminderService>(
  (ref) => throw UnimplementedError('reminderServiceProvider must be overridden'),
);

final attachmentServiceProvider = Provider<AttachmentService>((ref) => AttachmentService());

final notesRepositoryProvider = Provider<NotesRepository>(
  (ref) => NotesRepository(ref.watch(databaseProvider)),
);

final noteActionsProvider = Provider<NoteActions>(
  (ref) => NoteActions(
    ref.watch(notesRepositoryProvider),
    ref.watch(reminderServiceProvider),
    ref.watch(attachmentServiceProvider),
  ),
);

/// All notes with details; the home screen filters this in memory.
final allNotesProvider = StreamProvider<List<NoteDetails>>(
  (ref) => ref.watch(notesRepositoryProvider).watchAll(),
);

final labelsProvider = StreamProvider<List<NoteLabel>>(
  (ref) => ref.watch(notesRepositoryProvider).watchLabels(),
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(notesRepositoryProvider), ref.watch(attachmentServiceProvider)),
);
