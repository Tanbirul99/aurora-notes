import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:path/path.dart' as p;

import '../core/services/attachment_service.dart';
import 'db/app_database.dart';
import 'notes_repository.dart';

/// What a backup file holds, read before restoring so the user can confirm.
class BackupSummary {
  const BackupSummary({required this.notes, required this.labels, required this.photos, required this.exportedAt});
  final int notes;
  final int labels;
  final int photos;
  final DateTime? exportedAt;
}

class RestoreResult {
  const RestoreResult({required this.added, required this.skipped, required this.labelsAdded});
  final int added;

  /// Notes already on this phone (same title and creation time).
  final int skipped;
  final int labelsAdded;
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Exports every note (not trash) with its checklist, labels and photos to
/// one JSON file, and merges such a file back in.
class BackupService {
  BackupService(this.repo, this.files);

  final NotesRepository repo;
  final AttachmentService files;

  static const format = 'aurora-notes-backup';
  static const version = 1;

  AppDatabase get _db => repo.db;

  String suggestedFileName(DateTime now) => 'aurora-notes-${now.year}-${_two(now.month)}-${_two(now.day)}.json';

  static String _two(int v) => v.toString().padLeft(2, '0');

  // ------------------------------------------------------------ export

  Future<Uint8List> export({bool includePhotos = true, DateTime? now}) async {
    final all = (await repo.loadAll()).where((d) => !d.inTrash).toList();
    final labels = await _db.select(_db.labels).get();
    final notes = <Map<String, Object?>>[];
    for (final d in all) {
      final photos = <Map<String, String>>[];
      if (includePhotos) {
        for (final img in d.images) {
          final bytes = await files.readBytes(img.path);
          if (bytes == null) continue;
          photos.add({
            'ext': p.extension(img.path).isEmpty ? '.jpg' : p.extension(img.path),
            'data': base64Encode(bytes),
          });
        }
      }
      final n = d.note;
      notes.add({
        'title': n.title,
        'body': n.body,
        'kind': n.kind.name,
        'tint': n.tint.name,
        'pinned': n.isPinned,
        'archived': n.isArchived,
        'reminderAt': n.reminderAt?.toUtc().toIso8601String(),
        'createdAt': n.createdAt.toUtc().toIso8601String(),
        'updatedAt': n.updatedAt.toUtc().toIso8601String(),
        'items': [
          for (final i in d.items) {'text': i.content, 'checked': i.isChecked},
        ],
        'labels': [for (final l in d.labels) l.name],
        'photos': photos,
      });
    }
    final doc = {
      'format': format,
      'version': version,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'labels': [
        for (final l in labels) {'name': l.name, 'tint': l.tint.name},
      ],
      'notes': notes,
    };
    return Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent(' ').convert(doc)));
  }

  // ------------------------------------------------------------ restore

  Map<String, Object?> _parse(Uint8List bytes) {
    Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } catch (_) {
      throw const BackupFormatException('This file isn\'t an Aurora Notes backup.');
    }
    if (json is! Map<String, Object?> || json['format'] != format) {
      throw const BackupFormatException('This file isn\'t an Aurora Notes backup.');
    }
    final v = json['version'];
    if (v is! int || v > version) {
      throw const BackupFormatException(
        'This backup was made by a newer version of Aurora Notes. Update the app first.',
      );
    }
    return json;
  }

  List<Map<String, Object?>> _list(Object? v) => [
    if (v is List)
      for (final e in v)
        if (e is Map<String, Object?>) e,
  ];

  BackupSummary inspect(Uint8List bytes) {
    final json = _parse(bytes);
    final notes = _list(json['notes']);
    return BackupSummary(
      notes: notes.length,
      labels: _list(json['labels']).length,
      photos: notes.fold(0, (sum, n) => sum + _list(n['photos']).length),
      exportedAt: DateTime.tryParse('${json['exportedAt']}')?.toLocal(),
    );
  }

  T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
      values.where((e) => e.name == name).firstOrNull ?? fallback;

  DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

  // The database keeps times to the second.
  static String _sameNote(DateTime created, String title) => 'n|${created.millisecondsSinceEpoch ~/ 1000}|$title';

  static String _sameText(String kind, String title, String body, List<(String, bool)> items) =>
      't|$kind|$title|$body|${[for (final (text, done) in items) '${done ? 1 : 0}$text'].join('\u0001')}';

  /// Adds the backup's notes to this phone. Notes already here are skipped,
  /// so restoring twice is harmless.
  Future<RestoreResult> restore(Uint8List bytes) async {
    final json = _parse(bytes);

    // Labels, matched by name (case-insensitive).
    final existing = {for (final l in await _db.select(_db.labels).get()) l.name.toLowerCase(): l.id};
    var labelsAdded = 0;
    for (final l in _list(json['labels'])) {
      final name = '${l['name'] ?? ''}'.trim();
      if (name.isEmpty || existing.containsKey(name.toLowerCase())) continue;
      existing[name.toLowerCase()] = await repo.createLabel(name, _enum(NoteTint.values, l['tint'], NoteTint.blue));
      labelsAdded++;
    }

    // A note counts as already here if it has the same title and creation
    // time (the same note), or exactly the same text (for example the welcome
    // notes every fresh install starts with). Notes in the trash don't count:
    // restoring a backup is how you get a deleted note back.
    final have = <String>{};
    for (final d in await repo.loadAll()) {
      if (d.inTrash) continue;
      have
        ..add(_sameNote(d.note.createdAt, d.note.title))
        ..add(
          _sameText(d.note.kind.name, d.note.title, d.note.body, [for (final i in d.items) (i.content, i.isChecked)]),
        );
    }
    var added = 0, skipped = 0;
    for (final n in _list(json['notes'])) {
      final created = _date(n['createdAt']) ?? DateTime.now();
      final title = '${n['title'] ?? ''}';
      final kind = _enum(NoteKind.values, n['kind'], NoteKind.text);
      final keys = [
        _sameNote(created, title),
        _sameText(kind.name, title, '${n['body'] ?? ''}', [
          for (final i in _list(n['items'])) ('${i['text'] ?? ''}', i['checked'] == true),
        ]),
      ];
      if (keys.any(have.contains)) {
        skipped++;
        continue;
      }
      have.addAll(keys);
      final archived = n['archived'] == true;
      await _db.transaction(() async {
        final id = await _db
            .into(_db.notes)
            .insert(
              NotesCompanion.insert(
                title: Value(title),
                body: Value('${n['body'] ?? ''}'),
                kind: Value(kind),
                tint: Value(_enum(NoteTint.values, n['tint'], NoteTint.none)),
                isPinned: Value(n['pinned'] == true && !archived),
                isArchived: Value(archived),
                reminderAt: Value(_date(n['reminderAt'])),
                sortOrder: Value(-created.millisecondsSinceEpoch.toDouble()),
                createdAt: Value(created),
                updatedAt: Value(_date(n['updatedAt']) ?? created),
              ),
            );
        var order = 0;
        for (final item in _list(n['items'])) {
          await _db
              .into(_db.checklistItems)
              .insert(
                ChecklistItemsCompanion.insert(
                  noteId: id,
                  content: Value('${item['text'] ?? ''}'),
                  isChecked: Value(item['checked'] == true),
                  sortOrder: Value((order++).toDouble()),
                ),
              );
        }
        final names = n['labels'];
        if (names is List) {
          for (final name in names) {
            final labelId = existing['$name'.toLowerCase()];
            if (labelId != null) await repo.setNoteLabel(id, labelId, true);
          }
        }
        for (final photo in _list(n['photos'])) {
          final data = photo['data'];
          if (data is! String) continue;
          final path = await files.saveBytes(base64Decode(data), ext: '${photo['ext'] ?? '.jpg'}');
          if (path != null) await repo.addImage(id, path);
        }
      });
      added++;
    }
    return RestoreResult(added: added, skipped: skipped, labelsAdded: labelsAdded);
  }
}
