import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../brand/aurora_mark.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/color_x.dart';
import '../../core/theme/tokens.dart';
import '../../data/db/app_database.dart';
import '../../data/note_actions.dart';
import '../../data/notes_repository.dart';
import '../../data/providers.dart';
import '../../ui/glass/glass.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/motion/staggered_entrance.dart';
import '../labels/label_sheets.dart';
import '../notes/note_card.dart';
import '../notes/tint_picker.dart';
import '../notes/tint_x.dart';
import 'empty_state.dart';
import 'home_filter.dart';

String _notes(int n) => n == 1 ? '1 note' : '$n notes';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _search = TextEditingController();

  /// Selected note ids (multi-select mode when not empty).
  final _selected = <int>{};

  /// Notes swiped away whose change hasn't reached the list yet.
  final _hidden = <int>{};

  /// Cards cascade in only right after the screen (or view) appears.
  DateTime _cascadeUntil = DateTime.now().add(const Duration(milliseconds: 1200));

  NoteActions get _actions => ref.read(noteActionsProvider);
  bool get _selecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(homeFilterProvider).query;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _recascade() => _cascadeUntil = DateTime.now().add(const Duration(milliseconds: 1000));

  void _setView(HomeView v) {
    if (v == ref.read(homeFilterProvider).view) return;
    setState(() {
      _selected.clear();
      _recascade();
    });
    ref.read(homeFilterProvider.notifier).setView(v);
  }

  // ------------------------------------------------------------ actions

  Future<void> _create(NoteKind kind) async {
    HapticFeedback.mediumImpact();
    final f = ref.read(homeFilterProvider);
    final id = await ref
        .read(notesRepositoryProvider)
        .createNote(kind: kind, labelId: f.view == HomeView.notes ? f.labelId : null);
    if (!mounted) return;
    context.push('/note/$id');
  }

  void _tapNote(NoteDetails d) {
    if (_selecting) {
      HapticFeedback.selectionClick();
      setState(() => _selected.contains(d.id) ? _selected.remove(d.id) : _selected.add(d.id));
    } else {
      context.push('/note/${d.id}');
    }
  }

  void _longPressNote(NoteDetails d) {
    HapticFeedback.mediumImpact();
    setState(() => _selected.add(d.id));
  }

  void _toast(String message, IconData icon, [UndoAction? undo, VoidCallback? beforeUndo]) {
    GlassToast.show(
      context,
      message,
      icon: icon,
      actionLabel: undo == null ? null : 'Undo',
      onAction: undo == null
          ? null
          : () {
              beforeUndo?.call();
              undo();
            },
    );
  }

  /// Swiping a card: archive, unarchive or restore, by view.
  Future<void> _swiped(NoteDetails d) async {
    final view = ref.read(homeFilterProvider).view;
    setState(() => _hidden.add(d.id));
    void unhide() {
      if (mounted) setState(() => _hidden.remove(d.id));
    }

    switch (view) {
      case HomeView.notes:
      case HomeView.reminders:
        _toast('Note archived', Icons.archive_rounded, await _actions.setArchived([d.id], true), unhide);
      case HomeView.archive:
        _toast('Note unarchived', Icons.unarchive_rounded, await _actions.setArchived([d.id], false), unhide);
      case HomeView.trash:
        _toast('Note restored', Icons.restore_rounded, await _actions.restoreFromTrash([d.id]), unhide);
    }
  }

  Future<void> _bulk(String message, IconData icon, Future<UndoAction> Function(List<int> ids) run) async {
    final ids = _selected.toList();
    setState(_selected.clear);
    final undo = await run(ids);
    if (mounted) _toast(message, icon, undo);
  }

  void _bulkTint(List<NoteDetails> selected) {
    final tints = {for (final d in selected) d.note.tint};
    showGlassSheet<void>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle('Glass colour', subtitle: 'For ${_notes(selected.length)}.'),
          TintPicker(
            selected: tints.length == 1 ? tints.first : null,
            onChanged: (t) {
              Navigator.pop(ctx);
              _bulk('Colour changed', Icons.palette_rounded, (ids) => _actions.setTint(ids, t));
            },
          ),
          const SizedBox(height: Space.md),
        ],
      ),
    );
  }

  Future<bool> _confirmForever({required String title, required String message, required String action}) async {
    final ok = await showGlassSheet<bool>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(title, subtitle: message),
          GlassButton(
            label: action,
            icon: Icons.delete_forever_rounded,
            expand: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
          const SizedBox(height: Space.sm),
          GlassButton(
            label: 'Cancel',
            variant: GlassButtonVariant.ghost,
            expand: true,
            onPressed: () => Navigator.pop(ctx, false),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _deleteSelectedForever() async {
    final ids = _selected.toList();
    final ok = await _confirmForever(
      title: 'Delete forever?',
      message: '${_notes(ids.length)} and their photos will be gone for good. This can\'t be undone.',
      action: 'Delete forever',
    );
    if (!ok || !mounted) return;
    setState(_selected.clear);
    await _actions.deleteForever(ids);
    if (mounted) _toast('${_notes(ids.length)} deleted', Icons.delete_forever_rounded);
  }

  Future<void> _emptyTrash(int count) async {
    final ok = await _confirmForever(
      title: 'Empty trash?',
      message: 'All ${_notes(count)} in trash and their photos will be gone for good. This can\'t be undone.',
      action: 'Empty trash',
    );
    if (!ok || !mounted) return;
    await _actions.emptyTrash();
    if (mounted) _toast('Trash emptied', Icons.delete_sweep_rounded);
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final filter = ref.watch(homeFilterProvider);
    final notesAsync = ref.watch(allNotesProvider);
    final all = notesAsync.value;
    final labels = ref.watch(labelsProvider).value ?? const <NoteLabel>[];
    final now = DateTime.now();

    // A filtered label that was deleted: go back to all notes.
    if (filter.labelId != null && ref.read(labelsProvider).hasValue && !labels.any((l) => l.id == filter.labelId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(homeFilterProvider.notifier).setLabel(null));
    }

    final sections = all == null ? const <HomeSection>[] : buildSections(all, filter, now);
    final visible = {
      for (final s in sections)
        for (final n in s.notes) n.id,
    };
    _hidden.removeWhere((id) => !visible.contains(id));
    _selected.removeWhere((id) => !visible.contains(id));
    final shown = [
      for (final s in sections)
        if (s.notes.any((n) => !_hidden.contains(n.id)))
          HomeSection(s.title, s.icon, s.notes.where((n) => !_hidden.contains(n.id)).toList()),
    ];
    final selectedNotes = [for (final s in sections) ...s.notes.where((n) => _selected.contains(n.id))];
    final cascade = now.isBefore(_cascadeUntil);
    final top = GlassHeader.extentOf(context) + Space.lg;
    final showFab = filter.view == HomeView.notes || filter.view == HomeView.reminders;
    final trashCount = all?.where((d) => d.inTrash).length ?? 0;

    var index = 3;
    final slivers = <Widget>[];
    for (final s in shown) {
      slivers.add(_SectionLabel(icon: s.icon, label: s.title, index: cascade ? index++ : 0));
      slivers.add(
        _NoteMasonry(
          key: ValueKey('${filter.view}-${s.title}-${filter.grid}'),
          notes: s.notes,
          grid: filter.grid,
          itemBuilder: (d, i) {
            final card = NoteCard(
              details: d,
              query: filter.query,
              selected: _selected.contains(d.id),
              footnote: d.inTrash ? trashFootnote(d, now) : null,
              onTap: () => _tapNote(d),
              onLongPress: () => _longPressNote(d),
            );
            return StaggeredEntrance(
              index: cascade ? index + i : 0,
              child: _selecting
                  ? card
                  : _Swipeable(id: d.id, view: filter.view, onSwiped: () => _swiped(d), child: card),
            );
          },
        ),
      );
      index += s.notes.length.clamp(0, 6);
    }

    return PopScope(
      canPop: !_selecting && filter.view == HomeView.notes && filter.query.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          setState(_selected.clear);
        } else if (filter.query.isNotEmpty) {
          _search.clear();
          ref.read(homeFilterProvider.notifier).setQuery('');
          FocusScope.of(context).unfocus();
        } else {
          _setView(HomeView.notes);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: BackdropGroup(
          child: Stack(
            children: [
              CustomScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(Space.lg, top, Space.lg, 0),
                    sliver: SliverList.list(
                      children: [
                        StaggeredEntrance(
                          key: ValueKey('intro-${filter.view}'),
                          index: 0,
                          child: _Intro(
                            view: filter.view,
                            all: all ?? const [],
                            now: now,
                            onEmptyTrash: trashCount == 0 ? null : () => _emptyTrash(trashCount),
                          ),
                        ),
                        const SizedBox(height: Space.lg),
                        StaggeredEntrance(
                          index: 1,
                          child: GlassSearchBar(
                            controller: _search,
                            hint: switch (filter.view) {
                              HomeView.notes => 'Search your notes',
                              HomeView.reminders => 'Search reminders',
                              HomeView.archive => 'Search the archive',
                              HomeView.trash => 'Search trash',
                            },
                            onChanged: (q) => ref.read(homeFilterProvider.notifier).setQuery(q),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (filter.query.isNotEmpty)
                                  GlassIconButton(
                                    icon: Icons.close_rounded,
                                    tooltip: 'Clear search',
                                    size: 42,
                                    onPressed: () {
                                      _search.clear();
                                      ref.read(homeFilterProvider.notifier).setQuery('');
                                    },
                                  ),
                                GlassIconButton(
                                  icon: filter.grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                                  tooltip: filter.grid ? 'List view' : 'Grid view',
                                  size: 42,
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    setState(_recascade);
                                    ref.read(homeFilterProvider.notifier).toggleGrid();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.md),
                      ],
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: AnimatedSize(
                      duration: Motion.base,
                      curve: Motion.emphasized,
                      alignment: Alignment.topCenter,
                      child: filter.view == HomeView.notes
                          ? StaggeredEntrance(
                              index: 2,
                              child: _LabelRow(
                                labels: labels,
                                selected: filter.labelId,
                                onSelect: (id) {
                                  HapticFeedback.selectionClick();
                                  setState(_recascade);
                                  ref.read(homeFilterProvider.notifier).setLabel(id);
                                },
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ),
                  ...slivers,
                  if (all != null && shown.isEmpty)
                    SliverToBoxAdapter(
                      child: StaggeredEntrance(
                        key: ValueKey('empty-${filter.view}-${filter.query.isEmpty}'),
                        index: 2,
                        child: _emptyFor(filter, labels),
                      ),
                    ),
                  SliverToBoxAdapter(child: SizedBox(height: mq.padding.bottom + 120)),
                ],
              ),

              const Positioned.fill(child: EdgeVeils(bottomExtra: 48)),

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedSwitcher(
                  duration: Motion.base,
                  switchInCurve: Motion.emphasized,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, -0.25), end: Offset.zero).animate(a),
                      child: child,
                    ),
                  ),
                  child: _selecting
                      ? _SelectionHeader(
                          key: const ValueKey('select'),
                          count: _selected.length,
                          view: filter.view,
                          allPinned: selectedNotes.isNotEmpty && selectedNotes.every((d) => d.note.isPinned),
                          onClose: () => setState(_selected.clear),
                          onPin: (pin) => _bulk(
                            pin ? 'Pinned' : 'Unpinned',
                            Icons.push_pin_rounded,
                            (ids) => _actions.setPinned(ids, pin),
                          ),
                          onTint: () => _bulkTint(selectedNotes),
                          onArchive: (archive) => _bulk(
                            '${_notes(_selected.length)} ${archive ? 'archived' : 'unarchived'}',
                            archive ? Icons.archive_rounded : Icons.unarchive_rounded,
                            (ids) => _actions.setArchived(ids, archive),
                          ),
                          onTrash: () => _bulk(
                            '${_notes(_selected.length)} moved to trash',
                            Icons.delete_outline_rounded,
                            _actions.moveToTrash,
                          ),
                          onRestore: () => _bulk(
                            '${_notes(_selected.length)} restored',
                            Icons.restore_rounded,
                            _actions.restoreFromTrash,
                          ),
                          onDeleteForever: _deleteSelectedForever,
                        )
                      : GlassHeader(
                          key: const ValueKey('main'),
                          leading: _AppMark(onLongPress: () => context.push('/components')),
                          title: AuroraGradientText(
                            'Aurora Notes',
                            style: Theme.of(context).textTheme.headlineSmall,
                            maxLines: 1,
                          ),
                          actions: [
                            GlassIconButton(
                              icon: Icons.settings_outlined,
                              tooltip: 'Settings',
                              onPressed: () => context.push('/settings'),
                            ),
                            const GlassThemeToggle(),
                          ],
                        ),
                ),
              ),

              Positioned(
                left: Space.lg,
                right: Space.sm,
                bottom: mq.padding.bottom + Space.sm,
                child: Row(
                  children: [
                    Expanded(
                      child: _Dock(selected: filter.view, onSelect: _setView),
                    ),
                    AnimatedSize(
                      duration: Motion.base,
                      curve: Motion.emphasized,
                      child: showFab
                          ? Padding(
                              padding: const EdgeInsets.only(left: Space.xs),
                              child: GlassFab(
                                tooltip: 'New note (hold for checklist)',
                                onPressed: () => _create(NoteKind.text),
                                onLongPress: () => _create(NoteKind.checklist),
                              ),
                            )
                          : const SizedBox(height: 64),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyFor(HomeFilter f, List<NoteLabel> labels) {
    if (f.query.trim().isNotEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        message: 'Nothing matches "${f.query.trim()}". Try fewer words.',
      );
    }
    switch (f.view) {
      case HomeView.notes:
        if (f.labelId != null) {
          final name = labels.where((l) => l.id == f.labelId).map((l) => l.name).firstOrNull ?? 'this label';
          return EmptyState(
            icon: Icons.label_outline_rounded,
            title: 'Nothing in $name yet',
            message: 'Notes you create here get the label automatically.',
          );
        }
        return const EmptyState(
          icon: Icons.auto_awesome_rounded,
          title: 'Your ideas start here',
          message: 'Tap + for a note. Hold + for a checklist.',
        );
      case HomeView.reminders:
        return const EmptyState(
          icon: Icons.notifications_none_rounded,
          title: 'No reminders',
          message: 'Open a note and tap the bell to get a nudge at the right time.',
        );
      case HomeView.archive:
        return const EmptyState(
          icon: Icons.archive_outlined,
          title: 'Nothing archived',
          message: 'Swipe a note sideways to tuck it away here.',
        );
      case HomeView.trash:
        return const EmptyState(
          icon: Icons.delete_outline_rounded,
          title: 'Trash is empty',
          message: 'Deleted notes wait here for 7 days before they\'re gone.',
        );
    }
  }
}

// ------------------------------------------------------------ pieces

class _Intro extends StatelessWidget {
  const _Intro({required this.view, required this.all, required this.now, this.onEmptyTrash});

  final HomeView view;
  final List<NoteDetails> all;
  final DateTime now;
  final VoidCallback? onEmptyTrash;

  static String _greeting(DateTime now) {
    final h = now.hour;
    if (h < 5) return 'Good night';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (title, subtitle) = switch (view) {
      HomeView.notes => (_greeting(now), _summary()),
      HomeView.reminders => ('Reminders', 'Notes with a time attached.'),
      HomeView.archive => ('Archive', 'Out of the way, still searchable.'),
      HomeView.trash => ('Trash', 'Notes here are deleted for good after 7 days.'),
    };
    return Padding(
      padding: const EdgeInsets.only(left: Space.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.headlineMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: text.bodyMedium),
              ],
            ),
          ),
          if (view == HomeView.trash && onEmptyTrash != null)
            GlassButton(
              label: 'Empty',
              icon: Icons.delete_sweep_rounded,
              variant: GlassButtonVariant.glass,
              compact: true,
              onPressed: onEmptyTrash,
            ),
        ],
      ),
    );
  }

  String _summary() {
    final live = all.where((d) => !d.inTrash && !d.note.isArchived && !d.isEmpty).length;
    final today = all.where((d) {
      final r = d.note.reminderAt;
      return !d.inTrash &&
          r != null &&
          r.isAfter(now) &&
          r.year == now.year &&
          r.month == now.month &&
          r.day == now.day;
    }).length;
    if (live == 0) return 'A fresh, quiet space.';
    final reminders = today == 0 ? '' : ' · $today ${today == 1 ? 'reminder' : 'reminders'} today';
    return '${_notes(live)}$reminders';
  }
}

class _AppMark extends StatelessWidget {
  const _AppMark({this.onLongPress});
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final mark = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        boxShadow: [BoxShadow(color: p.blue.withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: const AuroraMark(size: 38),
    );
    // The component gallery is a developer tool: reachable in debug builds
    // only, and hidden from screen readers.
    return ExcludeSemantics(
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPress: kDebugMode ? onLongPress : null,
        child: mark,
      ),
    );
  }
}

class _LabelRow extends StatelessWidget {
  const _LabelRow({required this.labels, required this.selected, required this.onSelect});

  final List<NoteLabel> labels;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.sm),
        children: [
          GlassChip(
            label: 'All notes',
            icon: Icons.auto_awesome_rounded,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final l in labels) ...[
            const SizedBox(width: Space.sm),
            GlassChip(
              label: l.name,
              tint: l.tint.aurora,
              showDot: true,
              selected: selected == l.id,
              onTap: () => onSelect(selected == l.id ? null : l.id),
            ),
          ],
          const SizedBox(width: Space.sm),
          GlassChip(
            label: labels.isEmpty ? 'Add label' : 'Edit',
            icon: labels.isEmpty ? Icons.new_label_outlined : Icons.tune_rounded,
            tint: AuroraTint.green,
            onTap: () => showManageLabelsSheet(context),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.label, required this.index});

  final IconData icon;
  final String label;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.md, Space.xl, Space.md),
      sliver: SliverToBoxAdapter(
        child: StaggeredEntrance(
          key: ValueKey(label),
          index: index,
          child: Row(
            children: [
              Icon(icon, size: 14, color: p.textTertiary),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: p.textTertiary, letterSpacing: 1.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two balanced columns (grid) or one column (list).
class _NoteMasonry extends StatelessWidget {
  const _NoteMasonry({super.key, required this.notes, required this.grid, required this.itemBuilder});

  final List<NoteDetails> notes;
  final bool grid;
  final Widget Function(NoteDetails d, int i) itemBuilder;

  Widget _cell(NoteDetails d, int i) => Padding(
    key: ValueKey(d.id),
    padding: const EdgeInsets.only(bottom: Space.md),
    child: itemBuilder(d, i),
  );

  @override
  Widget build(BuildContext context) {
    if (!grid) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg),
        sliver: SliverList.list(children: [for (var i = 0; i < notes.length; i++) _cell(notes[i], i)]),
      );
    }
    final cols = [<Widget>[], <Widget>[]];
    final heights = [0.0, 0.0];
    for (var i = 0; i < notes.length; i++) {
      final c = heights[0] <= heights[1] ? 0 : 1;
      cols[c].add(_cell(notes[i], i));
      heights[c] += estimateCardHeight(notes[i]);
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Space.lg),
      sliver: SliverToBoxAdapter(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Column(children: cols[0])),
            const SizedBox(width: Space.md),
            Expanded(child: Column(children: cols[1])),
          ],
        ),
      ),
    );
  }
}

/// Swipe sideways to archive (or unarchive / restore, by view).
class _Swipeable extends StatelessWidget {
  const _Swipeable({required this.id, required this.view, required this.onSwiped, required this.child});

  final int id;
  final HomeView view;
  final VoidCallback onSwiped;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (icon, label, tint) = switch (view) {
      HomeView.notes || HomeView.reminders => (Icons.archive_rounded, 'Archive', AuroraTint.blue),
      HomeView.archive => (Icons.unarchive_rounded, 'Unarchive', AuroraTint.green),
      HomeView.trash => (Icons.restore_rounded, 'Restore', AuroraTint.green),
    };
    Widget bg(Alignment a) => _SwipeBackground(icon: icon, label: label, tint: tint, alignment: a);
    return Dismissible(
      key: ValueKey('swipe-$id'),
      background: bg(Alignment.centerLeft),
      secondaryBackground: bg(Alignment.centerRight),
      dismissThresholds: const {DismissDirection.startToEnd: 0.35, DismissDirection.endToStart: 0.35},
      onUpdate: (u) {
        if (u.reached && !u.previousReached) HapticFeedback.lightImpact();
      },
      onDismissed: (_) => onSwiped(),
      child: child,
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({required this.icon, required this.label, required this.tint, required this.alignment});

  final IconData icon;
  final String label;
  final AuroraTint tint;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final hue = p.tint(tint);
    final left = alignment == Alignment.centerLeft;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: Radii.lgAll,
        gradient: LinearGradient(
          begin: left ? Alignment.centerLeft : Alignment.centerRight,
          end: left ? Alignment.centerRight : Alignment.centerLeft,
          colors: [hue.withValues(alpha: 0.45), hue.withValues(alpha: 0.0)],
        ),
      ),
      child: Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: p.textPrimary),
              const SizedBox(height: 4),
              Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: p.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionHeader extends StatelessWidget {
  const _SelectionHeader({
    super.key,
    required this.count,
    required this.view,
    required this.allPinned,
    required this.onClose,
    required this.onPin,
    required this.onTint,
    required this.onArchive,
    required this.onTrash,
    required this.onRestore,
    required this.onDeleteForever,
  });

  final int count;
  final HomeView view;
  final bool allPinned;
  final VoidCallback onClose;
  final ValueChanged<bool> onPin;
  final VoidCallback onTint;
  final ValueChanged<bool> onArchive;
  final VoidCallback onTrash;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GlassHeader(
      leading: GlassIconButton(icon: Icons.close_rounded, tooltip: 'Cancel selection', onPressed: onClose),
      title: AnimatedSwitcher(
        duration: Motion.fast,
        transitionBuilder: (child, a) => ScaleTransition(
          scale: a,
          child: FadeTransition(opacity: a, child: child),
        ),
        child: Text('$count selected', key: ValueKey(count), style: text.titleMedium),
      ),
      actions: view == HomeView.trash
          ? [
              GlassIconButton(icon: Icons.restore_rounded, tooltip: 'Restore', onPressed: onRestore),
              GlassIconButton(
                icon: Icons.delete_forever_rounded,
                tooltip: 'Delete forever',
                onPressed: onDeleteForever,
              ),
            ]
          : [
              if (view != HomeView.archive)
                GlassIconButton(
                  icon: allPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  tooltip: allPinned ? 'Unpin' : 'Pin',
                  filled: allPinned,
                  onPressed: () => onPin(!allPinned),
                ),
              GlassIconButton(icon: Icons.palette_outlined, tooltip: 'Colour', onPressed: onTint),
              GlassIconButton(
                icon: view == HomeView.archive ? Icons.unarchive_outlined : Icons.archive_outlined,
                tooltip: view == HomeView.archive ? 'Unarchive' : 'Archive',
                onPressed: () => onArchive(view != HomeView.archive),
              ),
              GlassIconButton(icon: Icons.delete_outline_rounded, tooltip: 'Move to trash', onPressed: onTrash),
            ],
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock({required this.selected, required this.onSelect});

  final HomeView selected;
  final ValueChanged<HomeView> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return GlassSurface(
      borderRadius: Radii.pillAll,
      blur: Blur.strong,
      padding: const EdgeInsets.symmetric(horizontal: Space.sm),
      child: SizedBox(
        height: 64,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (final v in HomeView.values)
              Pressable(
                pressedScale: 0.85,
                semanticLabel: v.dockLabel,
                onTap: () => onSelect(v),
                child: SizedBox(
                  width: 52,
                  height: 56,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedScale(
                        scale: v == selected ? 1.12 : 1,
                        duration: Motion.base,
                        curve: Motion.overshoot,
                        child: Icon(
                          v.icon,
                          size: 24,
                          color: v == selected ? (p.isDark ? p.blue.lighten(0.2) : p.blue) : p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      AnimatedContainer(
                        duration: Motion.base,
                        curve: Motion.emphasized,
                        width: v == selected ? 18 : 0,
                        height: 4,
                        decoration: BoxDecoration(
                          borderRadius: Radii.pillAll,
                          gradient: LinearGradient(colors: p.spectrum),
                          boxShadow: [BoxShadow(color: p.blue.withValues(alpha: 0.6), blurRadius: 8)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
