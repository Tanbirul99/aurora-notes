import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/theme_controller.dart';
import '../../data/notes_repository.dart';

enum HomeView {
  notes('Aurora Notes', Icons.sticky_note_2_rounded, 'Notes'),
  reminders('Reminders', Icons.notifications_none_rounded, 'Reminders'),
  archive('Archive', Icons.archive_outlined, 'Archive'),
  trash('Trash', Icons.delete_outline_rounded, 'Trash');

  const HomeView(this.title, this.icon, this.dockLabel);
  final String title;
  final IconData icon;
  final String dockLabel;
}

@immutable
class HomeFilter {
  const HomeFilter({this.view = HomeView.notes, this.labelId, this.query = '', this.grid = true});

  final HomeView view;

  /// Only notes with this label (notes view).
  final int? labelId;
  final String query;
  final bool grid;

  HomeFilter copyWith({HomeView? view, int? Function()? labelId, String? query, bool? grid}) => HomeFilter(
    view: view ?? this.view,
    labelId: labelId == null ? this.labelId : labelId(),
    query: query ?? this.query,
    grid: grid ?? this.grid,
  );
}

class HomeFilterController extends Notifier<HomeFilter> {
  static const _gridKey = 'home_grid';

  @override
  HomeFilter build() => HomeFilter(grid: ref.read(sharedPrefsProvider).getBool(_gridKey) ?? true);

  void setView(HomeView v) => state = state.copyWith(view: v);
  void setLabel(int? id) => state = state.copyWith(labelId: () => id);
  void setQuery(String q) => state = state.copyWith(query: q);

  void toggleGrid() {
    state = state.copyWith(grid: !state.grid);
    ref.read(sharedPrefsProvider).setBool(_gridKey, state.grid);
  }
}

final homeFilterProvider = NotifierProvider<HomeFilterController, HomeFilter>(HomeFilterController.new);

/// A titled group of cards on the home screen.
class HomeSection {
  const HomeSection(this.title, this.icon, this.notes);
  final String title;
  final IconData icon;
  final List<NoteDetails> notes;
}

/// Splits [all] into the sections the current view shows. Pure, so it is
/// easy to test.
List<HomeSection> buildSections(List<NoteDetails> all, HomeFilter f, DateTime now) {
  // A brand-new note stays hidden until it has content (it is discarded if
  // the editor closes empty).
  bool hit(NoteDetails d) => (d.inTrash || !d.isEmpty) && d.matches(f.query);
  final searching = f.query.trim().isNotEmpty;

  switch (f.view) {
    case HomeView.notes:
      bool labelled(NoteDetails d) => f.labelId == null || d.labels.any((l) => l.id == f.labelId);
      final live = all.where((d) => !d.inTrash && !d.note.isArchived && labelled(d) && hit(d)).toList();
      final pinned = live.where((d) => d.note.isPinned).toList();
      final others = live.where((d) => !d.note.isPinned).toList();
      final archived = searching
          ? all.where((d) => !d.inTrash && d.note.isArchived && labelled(d) && hit(d)).toList()
          : const <NoteDetails>[];
      return [
        if (pinned.isNotEmpty) HomeSection('PINNED', Icons.push_pin_rounded, pinned),
        if (others.isNotEmpty) HomeSection(pinned.isEmpty ? 'NOTES' : 'OTHERS', Icons.notes_rounded, others),
        if (archived.isNotEmpty) HomeSection('ARCHIVED', Icons.archive_outlined, archived),
      ];

    case HomeView.reminders:
      final withReminder = all.where((d) => !d.inTrash && d.note.reminderAt != null && hit(d)).toList();
      final upcoming = withReminder.where((d) => !d.note.reminderAt!.isBefore(now)).toList()
        ..sort((a, b) => a.note.reminderAt!.compareTo(b.note.reminderAt!));
      final past = withReminder.where((d) => d.note.reminderAt!.isBefore(now)).toList()
        ..sort((a, b) => b.note.reminderAt!.compareTo(a.note.reminderAt!));
      return [
        if (upcoming.isNotEmpty) HomeSection('UPCOMING', Icons.notifications_active_rounded, upcoming),
        if (past.isNotEmpty) HomeSection('EARLIER', Icons.history_rounded, past),
      ];

    case HomeView.archive:
      final archived = all.where((d) => !d.inTrash && d.note.isArchived && hit(d)).toList();
      return [if (archived.isNotEmpty) HomeSection('ARCHIVED', Icons.archive_outlined, archived)];

    case HomeView.trash:
      final trashed = all.where((d) => d.inTrash && hit(d)).toList()
        ..sort((a, b) => b.note.deletedAt!.compareTo(a.note.deletedAt!));
      return [if (trashed.isNotEmpty) HomeSection('IN TRASH', Icons.delete_outline_rounded, trashed)];
  }
}

/// "6 days left" for a note in trash.
String trashFootnote(NoteDetails d, DateTime now) {
  final expires = d.note.deletedAt!.add(NotesRepository.trashRetention);
  final days = expires.difference(now).inHours / 24;
  if (days <= 1) return 'Deletes today';
  return '${days.ceil()} days left';
}
