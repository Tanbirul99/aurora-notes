import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../ui/glass/glass.dart';
import '../../ui/motion/pressable.dart';
import '../notes/tint_x.dart';

/// Toggle which labels a note has, or create one on the spot.
Future<void> showLabelPickerSheet(BuildContext context, int noteId, Set<int> current) {
  return showGlassSheet<void>(context, builder: (_) => _LabelPicker(noteId: noteId, initial: current));
}

/// Create, rename, recolour and delete labels.
Future<void> showManageLabelsSheet(BuildContext context) {
  return showGlassSheet<void>(context, builder: (_) => const _ManageLabels());
}

NoteTint _nextTint(int count) => NoteTint.values[1 + count % 3];

class _NewLabelField extends ConsumerStatefulWidget {
  const _NewLabelField({this.onCreated});
  final ValueChanged<int>? onCreated;

  @override
  ConsumerState<_NewLabelField> createState() => _NewLabelFieldState();
}

class _NewLabelFieldState extends ConsumerState<_NewLabelField> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _c.text.trim();
    if (name.isEmpty) return;
    final labels = ref.read(labelsProvider).value ?? const <NoteLabel>[];
    if (labels.any((l) => l.name.toLowerCase() == name.toLowerCase())) {
      GlassToast.show(context, '"$name" already exists', icon: Icons.label_rounded);
      return;
    }
    final id = await ref.read(notesRepositoryProvider).createLabel(name, _nextTint(labels.length));
    _c.clear();
    HapticFeedback.lightImpact();
    widget.onCreated?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return GlassSurface(
      borderRadius: Radii.pillAll,
      blur: Blur.none,
      elevated: false,
      tint: AuroraTint.green,
      tintStrength: 0.06,
      padding: const EdgeInsets.only(left: Space.lg, right: Space.xs),
      child: Row(
        children: [
          Icon(Icons.new_label_outlined, color: p.green, size: 20),
          const SizedBox(width: Space.md),
          Expanded(
            child: TextField(
              controller: _c,
              maxLength: 40,
              style: text.bodyLarge,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _create(),
              decoration: InputDecoration.collapsed(
                hintText: 'New label',
                hintStyle: text.bodyLarge?.copyWith(color: p.textTertiary),
              ).copyWith(counterText: ''),
            ),
          ),
          GlassIconButton(icon: Icons.add_rounded, filled: true, size: 40, tooltip: 'Create label', onPressed: _create),
        ],
      ),
    );
  }
}

class _LabelPicker extends ConsumerStatefulWidget {
  const _LabelPicker({required this.noteId, required this.initial});
  final int noteId;
  final Set<int> initial;

  @override
  ConsumerState<_LabelPicker> createState() => _LabelPickerState();
}

class _LabelPickerState extends ConsumerState<_LabelPicker> {
  late final Set<int> _selected = {...widget.initial};

  Future<void> _toggle(int labelId) async {
    final on = !_selected.contains(labelId);
    setState(() => on ? _selected.add(labelId) : _selected.remove(labelId));
    await ref.read(notesRepositoryProvider).setNoteLabel(widget.noteId, labelId, on);
  }

  @override
  Widget build(BuildContext context) {
    final labels = ref.watch(labelsProvider).value ?? const <NoteLabel>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetTitle('Labels', subtitle: 'Tap to add or remove.'),
        if (labels.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.lg),
            child: Text('No labels yet. Create your first one below.', style: Theme.of(context).textTheme.bodyMedium),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: Space.lg),
            child: Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                for (final l in labels)
                  GlassChip(
                    label: l.name,
                    tint: l.tint.aurora,
                    showDot: true,
                    selected: _selected.contains(l.id),
                    onTap: () => _toggle(l.id),
                  ),
              ],
            ),
          ),
        _NewLabelField(onCreated: _toggle),
        const SizedBox(height: Space.md),
        Align(
          alignment: Alignment.centerLeft,
          child: GlassButton(
            label: 'Manage labels',
            icon: Icons.tune_rounded,
            variant: GlassButtonVariant.ghost,
            compact: true,
            onPressed: () {
              final nav = Navigator.of(context);
              nav.pop();
              showManageLabelsSheet(nav.context);
            },
          ),
        ),
      ],
    );
  }
}

class _ManageLabels extends ConsumerStatefulWidget {
  const _ManageLabels();

  @override
  ConsumerState<_ManageLabels> createState() => _ManageLabelsState();
}

class _ManageLabelsState extends ConsumerState<_ManageLabels> {
  int? _confirmDelete;

  @override
  Widget build(BuildContext context) {
    final labels = ref.watch(labelsProvider).value ?? const <NoteLabel>[];
    final repo = ref.read(notesRepositoryProvider);
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetTitle('Manage labels', subtitle: 'Tap a dot to change its colour.'),
        const _NewLabelField(),
        const SizedBox(height: Space.md),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              for (final l in labels)
                Padding(
                  key: ValueKey(l.id),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Pressable(
                        semanticLabel: 'Change colour of ${l.name}',
                        pressedScale: 0.8,
                        onTap: () => repo.setLabelTint(l.id, NoteTint.values[1 + l.tint.index % 3]),
                        child: SizedBox.square(
                          dimension: 40,
                          child: Center(
                            child: AnimatedContainer(
                              duration: Motion.base,
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.tint(l.tint.aurora),
                                boxShadow: [BoxShadow(color: p.tint(l.tint.aurora).withValues(alpha: 0.7), blurRadius: 10)],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      Expanded(
                        child: TextFormField(
                          initialValue: l.name,
                          style: text.bodyLarge,
                          maxLength: 40,
                          decoration: const InputDecoration.collapsed(hintText: '').copyWith(counterText: ''),
                          onFieldSubmitted: (v) {
                            if (v.trim().isNotEmpty) repo.renameLabel(l.id, v);
                          },
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        ),
                      ),
                      if (_confirmDelete == l.id)
                        GlassButton(
                          label: 'Delete',
                          compact: true,
                          variant: GlassButtonVariant.glass,
                          onPressed: () {
                            repo.deleteLabel(l.id);
                            setState(() => _confirmDelete = null);
                          },
                        )
                      else
                        GlassIconButton(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Delete ${l.name}',
                          size: 40,
                          onPressed: () => setState(() => _confirmDelete = l.id),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.sm),
        Text('Deleting a label keeps its notes.', style: text.bodySmall?.copyWith(color: p.textTertiary)),
      ],
    );
  }
}
