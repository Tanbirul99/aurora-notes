import 'package:aurora_notes/data/db/app_database.dart';
import 'package:aurora_notes/data/notes_repository.dart';
import 'package:aurora_notes/features/home/home_filter.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 21, 12);

NoteDetails n(
  int id, {
  String title = 'Note',
  bool pinned = false,
  bool archived = false,
  DateTime? deleted,
  DateTime? reminder,
  List<NoteLabel> labels = const [],
}) => NoteDetails(
  note: Note(
    id: id,
    title: title,
    body: '',
    kind: NoteKind.text,
    tint: NoteTint.none,
    isPinned: pinned,
    isArchived: archived,
    deletedAt: deleted,
    reminderAt: reminder,
    sortOrder: id.toDouble(),
    createdAt: now,
    updatedAt: now,
  ),
  labels: labels,
);

List<String> titles(List<HomeSection> s) => [for (final x in s) x.title];
List<int> ids(HomeSection s) => [for (final d in s.notes) d.id];

void main() {
  const work = NoteLabel(id: 7, name: 'Work', tint: NoteTint.blue);
  final all = [
    n(1, title: 'Pinned idea', pinned: true),
    n(2, title: 'Shopping', labels: const [work]),
    n(3, title: 'Old plans', archived: true),
    n(4, title: 'Gone', deleted: now.subtract(const Duration(days: 2))),
    n(5, title: 'Call mum', reminder: now.add(const Duration(hours: 3))),
    n(6, title: 'Paid rent', reminder: now.subtract(const Duration(days: 1))),
    n(7, title: ''), // a blank new note
  ];

  test('notes view splits pinned and others, hiding archive, trash and blanks', () {
    final s = buildSections(all, const HomeFilter(), now);
    expect(titles(s), ['PINNED', 'OTHERS']);
    expect(ids(s[0]), [1]);
    expect(ids(s[1]), [2, 5, 6]);
  });

  test('searching the notes view also finds archived notes', () {
    final s = buildSections(all, const HomeFilter(query: 'plans'), now);
    expect(titles(s), ['ARCHIVED']);
    expect(ids(s.single), [3]);
  });

  test('label filter keeps only labelled notes', () {
    final s = buildSections(all, const HomeFilter(labelId: 7), now);
    expect(titles(s), ['NOTES']);
    expect(ids(s.single), [2]);
  });

  test('reminders view orders upcoming soonest first, then earlier', () {
    final s = buildSections(all, const HomeFilter(view: HomeView.reminders), now);
    expect(titles(s), ['UPCOMING', 'EARLIER']);
    expect(ids(s[0]), [5]);
    expect(ids(s[1]), [6]);
  });

  test('archive and trash views', () {
    expect(ids(buildSections(all, const HomeFilter(view: HomeView.archive), now).single), [3]);
    final trash = buildSections(all, const HomeFilter(view: HomeView.trash), now).single;
    expect(ids(trash), [4]);
    expect(trashFootnote(trash.notes.single, now), '5 days left');
  });
}
