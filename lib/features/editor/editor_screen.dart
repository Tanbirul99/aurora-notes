import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:material_ui/material_ui.dart';

import '../../core/format/friendly_time.dart';
import '../../core/services/attachment_service.dart';
import '../../core/services/reminder_service.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/db/app_database.dart';
import '../../data/note_actions.dart';
import '../../data/notes_repository.dart';
import '../../data/providers.dart';
import '../../ui/glass/glass.dart';
import '../../ui/motion/check_burst.dart';
import '../../ui/motion/pressable.dart';
import '../labels/label_sheets.dart';
import '../notes/note_hero.dart';
import '../notes/tint_picker.dart';
import '../notes/tint_x.dart';
import 'edit_history.dart';
import 'note_image.dart';
import 'reminder_sheet.dart';

/// One checklist row while editing.
class _Item {
  _Item(String text, {this.checked = false}) : text = TextEditingController(text: text);

  final Key key = UniqueKey();
  final TextEditingController text;
  final FocusNode focus = FocusNode();
  bool checked;

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

/// Everything undo/redo restores.
@immutable
class _Snap {
  const _Snap(this.title, this.body, this.kind, this.items);

  final String title;
  final String body;
  final NoteKind kind;
  final List<(String, bool)> items;

  @override
  bool operator ==(Object other) =>
      other is _Snap &&
      other.title == title &&
      other.body == body &&
      other.kind == kind &&
      listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(title, body, kind, items.length);
}

/// Full-screen note editor. Content autosaves while you type; colour, pin,
/// labels and reminder apply instantly. An empty note is discarded on exit.
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.noteId});

  final int noteId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  final _items = <_Item>[];
  final _history = EditHistory<_Snap>();

  /// Items just ticked: they stay in place for a moment (fill, burst,
  /// strike through) before gliding into Completed.
  final _settling = <_Item>{};

  late final NotesRepository _repo;
  late final NoteActions _actions;
  late final ReminderService _reminders;
  late final AttachmentService _files;

  NoteKind _kind = NoteKind.text;
  NoteDetails? _loaded;
  bool _ready = false;
  bool _dirty = false;
  bool _restoring = false;
  bool _finished = false;
  bool _showDone = true;
  Timer? _saveTimer;
  Timer? _historyTimer;

  int get _id => widget.noteId;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(notesRepositoryProvider);
    _actions = ref.read(noteActionsProvider);
    _reminders = ref.read(reminderServiceProvider);
    _files = ref.read(attachmentServiceProvider);
    _title.addListener(_changed);
    _body.addListener(_changed);
    _load();
  }

  Future<void> _load() async {
    final d = await _repo.load(_id);
    if (!mounted) return;
    _loaded = d;
    if (d != null) {
      _restoring = true;
      _title.text = d.note.title;
      _body.text = d.note.body;
      _kind = d.note.kind;
      _setItems([for (final i in d.items) (i.content, i.isChecked)]);
      _restoring = false;
      _history.reset(_snap());
    }
    setState(() => _ready = true);

    // A brand-new note: wait for the open animation, then bring up the keyboard.
    if (d != null && d.isEmpty && !d.inTrash) {
      Future.delayed(Motion.slow, () {
        if (!mounted) return;
        if (_kind == NoteKind.checklist && _items.isNotEmpty) {
          _items.first.focus.requestFocus();
        } else {
          _bodyFocus.requestFocus();
        }
      });
    }
  }

  // ------------------------------------------------------------ state helpers

  _Snap _snap() => _Snap(
    _title.text,
    _body.text,
    _kind,
    [for (final i in _items) (i.text.text, i.checked)],
  );

  List<_Item> get _open => _items.where((i) => !i.checked || _settling.contains(i)).toList();
  List<_Item> get _done => _items.where((i) => i.checked && !_settling.contains(i)).toList();

  /// Replaces the checklist rows. Reuses controllers when the row count is
  /// unchanged so focus and cursor survive undo/redo.
  void _setItems(List<(String, bool)> data) {
    final sorted = [...data.where((e) => !e.$2), ...data.where((e) => e.$2)];
    if (sorted.length == _items.length) {
      for (var i = 0; i < sorted.length; i++) {
        final item = _items[i];
        if (item.text.text != sorted[i].$1) {
          item.text.value = TextEditingValue(
            text: sorted[i].$1,
            selection: TextSelection.collapsed(offset: sorted[i].$1.length),
          );
        }
        item.checked = sorted[i].$2;
      }
      return;
    }
    final old = [..._items];
    _items
      ..clear()
      ..addAll([for (final e in sorted) _Item(e.$1, checked: e.$2)..text.addListener(_changed)]);
    // Old rows may still be on screen until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final i in old) {
        i.dispose();
      }
    });
  }

  void _changed() {
    if (_restoring) return;
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), _save);
    _historyTimer?.cancel();
    _historyTimer = Timer(const Duration(milliseconds: 650), _commitHistory);
  }

  void _commitHistory() {
    _historyTimer?.cancel();
    _historyTimer = null;
    _history.push(_snap());
    if (mounted) setState(() {});
  }

  /// A deliberate change (tick, add, delete, reorder, convert) gets its own
  /// undo step.
  void _structural(VoidCallback change) {
    if (_historyTimer != null) _commitHistory();
    setState(change);
    _changed();
    _commitHistory();
  }

  Future<void> _save() async {
    _saveTimer?.cancel();
    final d = _loaded;
    if (!_dirty || d == null || d.inTrash) return;
    _dirty = false;
    final title = _title.text;
    final body = _kind == NoteKind.text ? _body.text : '';
    final items = _kind == NoteKind.checklist
        ? [for (final i in _items) ChecklistDraft(i.text.text, checked: i.checked)]
        : const <ChecklistDraft>[];
    await _repo.saveContent(_id, title: title, body: body, kind: _kind, items: items);
  }

  bool get _contentEmpty =>
      _title.text.trim().isEmpty &&
      (_kind == NoteKind.text ? _body.text.trim().isEmpty : _items.every((i) => i.text.text.trim().isEmpty));

  // ------------------------------------------------------------ undo / redo

  bool get _canUndo => _history.canUndo || _historyTimer != null;

  void _undo() {
    if (_historyTimer != null) _commitHistory();
    final s = _history.undo();
    if (s != null) _apply(s);
  }

  void _redo() {
    final s = _history.redo();
    if (s != null) _apply(s);
  }

  void _apply(_Snap s) {
    _settling.clear();
    HapticFeedback.selectionClick();
    _restoring = true;
    if (_title.text != s.title) {
      _title.value = TextEditingValue(text: s.title, selection: TextSelection.collapsed(offset: s.title.length));
    }
    if (_body.text != s.body) {
      _body.value = TextEditingValue(text: s.body, selection: TextSelection.collapsed(offset: s.body.length));
    }
    _kind = s.kind;
    _setItems(s.items);
    _restoring = false;
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 300), _save);
    setState(() {});
  }

  // ------------------------------------------------------------ checklist

  void _toggleItem(_Item item) {
    HapticFeedback.lightImpact();
    if (_settling.remove(item)) {
      // Un-ticked again before it moved away.
      setState(() => item.checked = false);
      return;
    }
    if (!item.checked) {
      setState(() {
        item.checked = true;
        _settling.add(item);
      });
      _dirty = true;
      Future.delayed(const Duration(milliseconds: 480), () {
        if (!mounted || !_settling.remove(item)) return;
        _structural(() {
          _items
            ..remove(item)
            ..add(item);
        });
      });
      return;
    }
    _structural(() {
      item.checked = false;
      _items
        ..remove(item)
        ..insert(_items.where((i) => !i.checked).length, item);
    });
  }

  void _addItem({_Item? after}) {
    final item = _Item('')..text.addListener(_changed);
    _structural(() {
      final index = after == null ? _items.where((i) => !i.checked).length : _items.indexOf(after) + 1;
      _items.insert(index, item);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => item.focus.requestFocus());
  }

  void _removeItem(_Item item, {bool focusPrevious = false}) {
    final open = _open;
    final i = open.indexOf(item);
    _structural(() => _items.remove(item));
    if (focusPrevious && i > 0) {
      final prev = open[i - 1];
      prev.focus.requestFocus();
      prev.text.selection = TextSelection.collapsed(offset: prev.text.text.length);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => item.dispose());
  }

  void _reorder(int oldIndex, int newIndex) {
    if (_settling.isNotEmpty) return; // an item is mid-tick; positions are about to change
    HapticFeedback.selectionClick();
    _structural(() {
      final open = _open;
      final moved = open.removeAt(oldIndex);
      open.insert(newIndex, moved);
      _items
        ..removeWhere((i) => !i.checked)
        ..insertAll(0, open);
    });
  }

  void _toggleKind() {
    HapticFeedback.selectionClick();
    _structural(() {
      _restoring = true;
      if (_kind == NoteKind.text) {
        final lines = _body.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
        _body.clear();
        _setItems(lines.isEmpty ? [('', false)] : [for (final l in lines) (l, false)]);
        _kind = NoteKind.checklist;
      } else {
        final text = _items.map((i) => i.text.text.trim()).where((t) => t.isNotEmpty).join('\n');
        _setItems(const []);
        _body.text = text;
        _kind = NoteKind.text;
      }
      _restoring = false;
    });
  }

  // ------------------------------------------------------------ note actions

  NoteDetails? _live(List<NoteDetails>? all) {
    if (all == null) return _loaded;
    for (final n in all) {
      if (n.id == _id) return n;
    }
    return _loaded;
  }

  NoteDetails? get _current => _live(ref.read(allNotesProvider).value);

  /// Saves, closes the editor and shows [message] with an undo.
  Future<void> _leave(String message, UndoAction undo, {IconData icon = Icons.check_circle_rounded}) async {
    _finished = true;
    _dirty = true;
    await _save();
    if (!mounted) return;
    GlassToast.show(context, message, icon: icon, actionLabel: 'Undo', onAction: undo);
    context.pop();
  }

  Future<void> _togglePin() async {
    final d = _current;
    if (d == null) return;
    HapticFeedback.selectionClick();
    if (d.note.isArchived && !d.note.isPinned) await _repo.setArchived([_id], false);
    await _repo.setPinned([_id], !d.note.isPinned);
  }

  Future<void> _editReminder() async {
    final d = _current;
    if (d == null) return;
    final choice = await showReminderSheet(context, current: d.note.reminderAt);
    if (choice == null || !mounted) return;
    if (choice.when != null && _reminders.isSupported) {
      final allowed = await _reminders.requestPermission();
      if (!allowed && mounted) {
        GlassToast.show(context, 'Notifications are off for Aurora Notes. Turn them on in Settings.', icon: Icons.notifications_off_outlined);
      }
    }
    _dirty = true;
    await _save();
    final fresh = await _repo.load(_id);
    if (fresh == null) return;
    await _actions.setReminder(fresh, choice.when);
    if (mounted && choice.when != null) {
      GlassToast.show(context, 'Reminder set for ${FriendlyTime.reminder(choice.when!)}', icon: Icons.notifications_active_rounded);
    }
  }

  void _editTint() {
    showGlassSheet<void>(
      context,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final d = _live(ref.watch(allNotesProvider).value);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('Glass colour'),
              TintPicker(
                selected: d?.note.tint,
                onChanged: (t) => _repo.setTint([_id], t),
              ),
              const SizedBox(height: Space.md),
            ],
          );
        },
      ),
    );
  }

  void _editLabels() {
    final d = _current;
    if (d == null) return;
    showLabelPickerSheet(context, _id, {for (final l in d.labels) l.id});
  }

  Future<void> _addImage() async {
    final source = await showGlassSheet<ImageSource>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetTitle('Add a photo'),
          SheetAction(
            icon: Icons.photo_camera_outlined,
            label: 'Take photo',
            tint: AuroraTint.blue,
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          SheetAction(
            icon: Icons.photo_library_outlined,
            label: 'Choose from gallery',
            tint: AuroraTint.green,
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null) return;
    try {
      final path = await _files.pick(source);
      if (path == null) return;
      await _repo.addImage(_id, path);
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        GlassToast.show(context, 'Couldn\'t add the photo. Check camera and photo permissions.', icon: Icons.error_outline_rounded);
      }
    }
  }

  Future<void> _openImage(Attachment a, {required bool canRemove}) async {
    final remove = await showImageViewer(context, a.path, canRemove: canRemove);
    if (remove == true) {
      await _repo.removeImage(a.id);
      await _files.deleteFiles([a.path]);
      if (mounted) GlassToast.show(context, 'Photo removed', icon: Icons.delete_outline_rounded);
    }
  }

  void _more() {
    final d = _current;
    if (d == null) return;
    showGlassSheet<void>(
      context,
      builder: (ctx) {
        void run(Future<void> Function() action) {
          Navigator.pop(ctx);
          action();
        }

        if (d.inTrash) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('In trash'),
              SheetAction(icon: Icons.restore_rounded, label: 'Restore', tint: AuroraTint.green, onTap: () => run(_restore)),
              SheetAction(icon: Icons.delete_forever_rounded, label: 'Delete forever', destructive: true, onTap: () => run(_deleteForever)),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetTitle('Note'),
            SheetAction(icon: Icons.label_outline_rounded, label: 'Labels', tint: AuroraTint.green, onTap: () => run(() async => _editLabels())),
            SheetAction(icon: Icons.copy_rounded, label: 'Make a copy', tint: AuroraTint.blue, onTap: () => run(_copy)),
            SheetAction(
              icon: d.note.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
              label: d.note.isArchived ? 'Unarchive' : 'Archive',
              tint: AuroraTint.blue,
              onTap: () => run(() async {
                final undo = await _actions.setArchived([_id], !d.note.isArchived);
                await _leave(d.note.isArchived ? 'Note unarchived' : 'Note archived', undo, icon: Icons.archive_rounded);
              }),
            ),
            SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Move to trash',
              destructive: true,
              onTap: () => run(() async {
                final undo = await _actions.moveToTrash([_id]);
                await _leave('Moved to trash', undo, icon: Icons.delete_outline_rounded);
              }),
            ),
          ],
        );
      },
    );
  }

  Future<void> _restore() async {
    await _actions.restoreFromTrash([_id]);
    _loaded = await _repo.load(_id);
    if (mounted) {
      setState(() {});
      GlassToast.show(context, 'Note restored', icon: Icons.restore_rounded);
    }
  }

  Future<void> _deleteForever() async {
    final confirmed = await showGlassSheet<bool>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetTitle('Delete forever?', subtitle: 'This note and its photos will be gone for good. This can\'t be undone.'),
          GlassButton(label: 'Delete forever', icon: Icons.delete_forever_rounded, expand: true, onPressed: () => Navigator.pop(ctx, true)),
          const SizedBox(height: Space.sm),
          GlassButton(label: 'Cancel', variant: GlassButtonVariant.ghost, expand: true, onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _finished = true;
    GlassToast.show(context, 'Note deleted', icon: Icons.delete_forever_rounded);
    context.pop();
    await _actions.deleteForever([_id]);
  }

  Future<void> _copy() async {
    _dirty = true;
    await _save();
    final d = await _repo.load(_id);
    if (d == null) return;
    final copyId = await _actions.duplicate(d);
    if (!mounted) return;
    _finished = true;
    GlassToast.show(context, 'Copy created', icon: Icons.copy_rounded);
    context.pushReplacement('/note/$copyId');
  }

  /// Back gesture, back button or system back.
  void _onClosed() {
    if (_finished) return;
    _finished = true;
    final d = _current;
    if (d != null && !d.inTrash && _contentEmpty && d.images.isEmpty) {
      if (_loaded?.isEmpty ?? true) {
        // Opened as a new note and left blank: nothing worth keeping.
        GlassToast.show(context, 'Empty note discarded', icon: Icons.auto_delete_outlined);
        _actions.deleteForever([_id]);
      } else {
        // An existing note was cleared out: keep it recoverable.
        final toastContext = Navigator.of(context, rootNavigator: true).context;
        _dirty = true;
        _save().then((_) => _actions.moveToTrash([_id])).then((undo) {
          if (toastContext.mounted) {
            GlassToast.show(toastContext, 'Empty note moved to trash', icon: Icons.delete_outline_rounded, actionLabel: 'Undo', onAction: undo);
          }
        });
      }
      return;
    }
    _save();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _historyTimer?.cancel();
    if (!_finished) _save();
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final d = _live(ref.watch(allNotesProvider).value);
    final tint = d?.note.tint.aurora ?? AuroraTint.none;
    final inTrash = d?.inTrash ?? false;
    final top = GlassHeader.extentOf(context) + Space.md;
    final bottom = mq.padding.bottom + Space.sm + 60 + Space.md;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _onClosed();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: BackdropGroup(
          child: Stack(
            children: [
              Positioned(
                top: top,
                left: Space.md,
                right: Space.md,
                bottom: bottom,
                child: Hero(
                  tag: noteHeroTag(_id),
                  createRectTween: noteRectTween,
                  child: GlassSurface(
                    borderRadius: Radii.xlAll,
                    blur: Blur.strong,
                    tint: tint,
                    tintStrength: 0.24,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Positioned(
                top: top,
                left: Space.md,
                right: Space.md,
                bottom: bottom,
                child: ClipRRect(
                  borderRadius: Radii.xlAll,
                  child: AnimatedOpacity(
                    opacity: _ready ? 1 : 0,
                    duration: Motion.base,
                    child: !_ready
                        ? const SizedBox.shrink()
                        : d == null
                        ? _Missing(onBack: () => context.pop())
                        : _content(context, d, inTrash),
                  ),
                ),
              ),
              Positioned(top: 0, left: 0, right: 0, child: _header(context, d, inTrash)),
              Positioned(
                left: Space.md,
                right: Space.md,
                bottom: mq.padding.bottom + Space.sm,
                child: _toolbar(context, d, inTrash),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, NoteDetails? d, bool inTrash) {
    final p = AuroraPalette.of(context);
    final note = d?.note;
    final hasReminder = note?.reminderAt != null;
    return GlassHeader(
      leading: GlassIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: () => context.pop()),
      title: inTrash
          ? Text('In trash', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: p.purple))
          : note?.isArchived ?? false
          ? Text('Archived', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: p.textSecondary))
          : const SizedBox.shrink(),
      actions: [
        if (!inTrash && note != null) ...[
          GlassIconButton(
            icon: note.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
            tooltip: note.isPinned ? 'Unpin' : 'Pin',
            filled: note.isPinned,
            onPressed: _togglePin,
          ),
          GlassIconButton(
            icon: hasReminder ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
            tooltip: 'Reminder',
            filled: hasReminder,
            onPressed: _editReminder,
          ),
          GlassIconButton(icon: Icons.palette_outlined, tooltip: 'Colour', onPressed: _editTint),
        ],
        GlassIconButton(icon: Icons.more_vert_rounded, tooltip: 'More', onPressed: _more),
      ],
    );
  }

  Widget _toolbar(BuildContext context, NoteDetails? d, bool inTrash) {
    final p = AuroraPalette.of(context);
    final edited = d == null ? '' : FriendlyTime.edited(d.note.updatedAt);
    return GlassSurface(
      borderRadius: Radii.pillAll,
      blur: Blur.strong,
      padding: const EdgeInsets.symmetric(horizontal: Space.xs),
      child: SizedBox(
        height: 60,
        child: Row(
          children: [
            if (!inTrash) ...[
              _ToolButton(
                icon: _kind == NoteKind.text ? Icons.checklist_rounded : Icons.notes_rounded,
                tooltip: _kind == NoteKind.text ? 'Make a checklist' : 'Make plain text',
                onTap: _toggleKind,
              ),
              if (_files.isSupported) _ToolButton(icon: Icons.add_photo_alternate_outlined, tooltip: 'Add photo', onTap: _addImage),
              _ToolButton(icon: Icons.label_outline_rounded, tooltip: 'Labels', onTap: _editLabels),
            ],
            Expanded(
              child: Text(
                edited,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: p.textTertiary),
              ),
            ),
            if (!inTrash) ...[
              _ToolButton(icon: Icons.undo_rounded, tooltip: 'Undo', onTap: _canUndo ? _undo : null),
              _ToolButton(icon: Icons.redo_rounded, tooltip: 'Redo', onTap: _history.canRedo ? _redo : null),
            ],
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, NoteDetails d, bool inTrash) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final readOnly = inTrash;
    final open = _open;
    final done = _done;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Space.xl - 2, Space.xl - 4, Space.xl - 2, 0),
          sliver: SliverList.list(
            children: [
              if (inTrash) ...[_TrashBanner(onRestore: _restore), const SizedBox(height: Space.lg)],
              if (d.images.isNotEmpty) ...[
                _ImageGrid(images: d.images, onOpen: (a) => _openImage(a, canRemove: !readOnly)),
                const SizedBox(height: Space.lg),
              ],
              TextField(
                controller: _title,
                focusNode: _titleFocus,
                readOnly: readOnly,
                maxLines: null,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                style: text.headlineSmall,
                onSubmitted: (_) {
                  if (_kind == NoteKind.text) {
                    _bodyFocus.requestFocus();
                  } else if (_open.isNotEmpty) {
                    _open.first.focus.requestFocus();
                  } else {
                    _addItem();
                  }
                },
                decoration: InputDecoration.collapsed(
                  hintText: 'Title',
                  hintStyle: text.headlineSmall?.copyWith(color: p.textTertiary),
                ),
              ),
              const SizedBox(height: Space.md),
              if (_kind == NoteKind.text)
                TextField(
                  controller: _body,
                  focusNode: _bodyFocus,
                  readOnly: readOnly,
                  maxLines: null,
                  minLines: 3,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: text.bodyLarge,
                  decoration: InputDecoration.collapsed(
                    hintText: 'Note',
                    hintStyle: text.bodyLarge?.copyWith(color: p.textTertiary),
                  ),
                ),
            ],
          ),
        ),
        if (_kind == NoteKind.checklist) ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            sliver: SliverReorderableList(
              itemCount: open.length,
              onReorderItem: _reorder,
              proxyDecorator: (child, index, animation) => AnimatedBuilder(
                animation: animation,
                builder: (context, child) => Transform.scale(
                  scale: 1 + 0.03 * Curves.easeOut.transform(animation.value),
                  child: Material(type: MaterialType.transparency, child: child),
                ),
                child: GlassSurface(
                  borderRadius: Radii.mdAll,
                  blur: Blur.none,
                  tint: AuroraTint.blue,
                  tintStrength: 0.14,
                  child: child,
                ),
              ),
              itemBuilder: (context, i) => _ChecklistRow(
                key: open[i].key,
                item: open[i],
                index: i,
                readOnly: readOnly,
                onToggle: () => _toggleItem(open[i]),
                onSubmit: () => _addItem(after: open[i]),
                onRemove: (focusPrevious) => _removeItem(open[i], focusPrevious: focusPrevious),
              ),
            ),
          ),
          if (!readOnly)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              sliver: SliverToBoxAdapter(
                child: Pressable(
                  pressedScale: 0.97,
                  semanticLabel: 'Add list item',
                  onTap: _addItem,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(38, Space.sm, 0, Space.sm),
                    child: Row(
                      children: [
                        Icon(Icons.add_rounded, color: p.green, size: 22),
                        const SizedBox(width: Space.md),
                        Text('List item', style: text.bodyLarge?.copyWith(color: p.textTertiary)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (done.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Space.xl - 2, Space.sm, Space.xl - 2, 0),
              sliver: SliverToBoxAdapter(
                child: Pressable(
                  pressedScale: 0.97,
                  semanticLabel: _showDone ? 'Hide completed' : 'Show completed',
                  onTap: () => setState(() => _showDone = !_showDone),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.sm),
                    child: Row(
                      children: [
                        AnimatedRotation(
                          turns: _showDone ? 0 : -0.25,
                          duration: Motion.base,
                          curve: Motion.emphasized,
                          child: Icon(Icons.expand_more_rounded, color: p.textTertiary),
                        ),
                        const SizedBox(width: Space.sm),
                        Text('${done.length} completed', style: text.labelMedium?.copyWith(color: p.textTertiary)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (done.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              sliver: SliverToBoxAdapter(
                child: AnimatedSize(
                  duration: Motion.base,
                  curve: Motion.emphasized,
                  alignment: Alignment.topCenter,
                  child: _showDone
                      ? Column(
                          children: [
                            for (final item in done)
                              _ChecklistRow(
                                key: item.key,
                                item: item,
                                index: -1,
                                readOnly: readOnly,
                                onToggle: () => _toggleItem(item),
                                onSubmit: () {},
                                onRemove: (_) => _removeItem(item),
                              ),
                          ],
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ),
            ),
        ],
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Space.xl - 2, Space.lg, Space.xl - 2, 0),
          sliver: SliverToBoxAdapter(child: _MetaChips(details: d, onReminder: _editReminder, onLabels: _editLabels, readOnly: readOnly)),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: readOnly
                ? null
                : () {
                    if (_kind == NoteKind.text) {
                      _bodyFocus.requestFocus();
                      _body.selection = TextSelection.collapsed(offset: _body.text.length);
                    } else {
                      _addItem();
                    }
                  },
            child: const SizedBox(height: 96),
          ),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return AnimatedOpacity(
      opacity: onTap == null ? 0.32 : 1,
      duration: Motion.fast,
      child: Pressable(
        onTap: onTap,
        pressedScale: 0.82,
        semanticLabel: tooltip,
        child: SizedBox.square(dimension: 48, child: Icon(icon, color: p.textPrimary, size: 23)),
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    super.key,
    required this.item,
    required this.index,
    required this.readOnly,
    required this.onToggle,
    required this.onSubmit,
    required this.onRemove,
  });

  final _Item item;

  /// Position among open items; -1 for completed items (not draggable).
  final int index;
  final bool readOnly;
  final VoidCallback onToggle;
  final VoidCallback onSubmit;
  final void Function(bool focusPrevious) onRemove;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final done = item.checked;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          if (index >= 0 && !readOnly)
            ReorderableDragStartListener(
              index: index,
              child: SizedBox(
                width: 34,
                height: 44,
                child: Icon(Icons.drag_indicator_rounded, size: 20, color: p.textTertiary),
              ),
            )
          else
            const SizedBox(width: 34),
          _CheckCircle(checked: done, onTap: readOnly ? null : onToggle),
          const SizedBox(width: Space.md),
          Expanded(
            child: Focus(
              onKeyEvent: (node, event) {
                if (!readOnly &&
                    event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.backspace &&
                    item.text.text.isEmpty) {
                  onRemove(true);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: item.text,
                focusNode: item.focus,
                readOnly: readOnly,
                maxLines: null,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => onSubmit(),
                style: text.bodyLarge?.copyWith(
                  color: done ? p.textTertiary : p.textPrimary,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: p.textTertiary,
                ),
                decoration: InputDecoration.collapsed(
                  hintText: 'List item',
                  hintStyle: text.bodyLarge?.copyWith(color: p.textTertiary),
                ),
              ),
            ),
          ),
          if (!readOnly)
            ListenableBuilder(
              listenable: item.focus,
              builder: (context, _) => AnimatedOpacity(
                opacity: item.focus.hasFocus ? 1 : 0,
                duration: Motion.fast,
                child: IgnorePointer(
                  ignoring: !item.focus.hasFocus,
                  child: Pressable(
                    semanticLabel: 'Delete item',
                    pressedScale: 0.8,
                    onTap: () => onRemove(false),
                    child: SizedBox.square(dimension: 40, child: Icon(Icons.close_rounded, size: 18, color: p.textTertiary)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({required this.checked, this.onTap});

  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return Pressable(
      onTap: onTap,
      haptic: false,
      pressedScale: 0.8,
      semanticLabel: checked ? 'Mark not done' : 'Mark done',
      child: CheckBurst(
        checked: checked,
        child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.overshoot,
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: checked ? LinearGradient(colors: [p.green, Color.lerp(p.green, p.blue, 0.45)!]) : null,
          border: checked ? null : Border.all(color: p.textTertiary, width: 1.6),
          boxShadow: checked ? [BoxShadow(color: p.green.withValues(alpha: 0.5), blurRadius: 10)] : null,
        ),
        child: AnimatedSwitcher(
          duration: Motion.base,
          transitionBuilder: (child, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Motion.overshoot), child: child),
          child: checked
              ? Icon(Icons.check_rounded, key: const ValueKey(1), size: 15, color: p.isDark ? const Color(0xFF02140D) : Colors.white)
              : const SizedBox.shrink(key: ValueKey(0)),
        ),
      ),
      ),
    );
  }
}

class _ImageGrid extends StatelessWidget {
  const _ImageGrid({required this.images, required this.onOpen});

  final List<Attachment> images;
  final ValueChanged<Attachment> onOpen;

  @override
  Widget build(BuildContext context) {
    Widget tile(Attachment a, double height) => Pressable(
      pressedScale: 0.97,
      semanticLabel: 'Open photo',
      onTap: () => onOpen(a),
      child: ClipRRect(
        borderRadius: Radii.mdAll,
        child: SizedBox(height: height, width: double.infinity, child: NoteImage(path: a.path)),
      ),
    );
    if (images.length == 1) return tile(images.first, 220);
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - Space.sm) / 2;
        return Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [for (final a in images) SizedBox(width: w, child: tile(a, 140))],
        );
      },
    );
  }
}

class _MetaChips extends StatelessWidget {
  const _MetaChips({required this.details, required this.onReminder, required this.onLabels, required this.readOnly});

  final NoteDetails details;
  final VoidCallback onReminder;
  final VoidCallback onLabels;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final when = details.note.reminderAt;
    if (when == null && details.labels.isEmpty) return const SizedBox.shrink();
    final past = when != null && when.isBefore(DateTime.now());
    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        if (when != null)
          GlassChip(
            label: FriendlyTime.reminder(when),
            icon: past ? Icons.notifications_off_outlined : Icons.notifications_active_rounded,
            tint: AuroraTint.blue,
            selected: !past,
            onTap: readOnly ? null : onReminder,
          ),
        for (final l in details.labels)
          GlassChip(label: l.name, tint: l.tint.aurora, showDot: true, onTap: readOnly ? null : onLabels),
      ],
    );
  }
}

class _TrashBanner extends StatelessWidget {
  const _TrashBanner({required this.onRestore});
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return GlassSurface(
      borderRadius: Radii.mdAll,
      blur: Blur.none,
      elevated: false,
      tint: AuroraTint.purple,
      tintStrength: 0.16,
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.sm, Space.sm),
      child: Row(
        children: [
          Icon(Icons.delete_outline_rounded, color: p.purple, size: 20),
          const SizedBox(width: Space.md),
          Expanded(child: Text('In trash. Restore it to edit.', style: Theme.of(context).textTheme.bodyMedium)),
          GlassButton(label: 'Restore', compact: true, onPressed: onRestore),
        ],
      ),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('This note no longer exists.', style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: Space.lg),
          GlassButton(label: 'Back to notes', icon: Icons.arrow_back_rounded, onPressed: onBack),
        ],
      ),
    );
  }
}
