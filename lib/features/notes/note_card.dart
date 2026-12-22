import 'package:material_ui/material_ui.dart';

import '../../core/format/friendly_time.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../data/db/app_database.dart';
import '../../data/notes_repository.dart';
import '../../ui/glass/glass_surface.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/text/highlighted_text.dart';
import '../editor/note_image.dart';
import 'note_hero.dart';
import 'tint_x.dart';

/// Rough rendered height of a card, used to balance the masonry columns.
double estimateCardHeight(NoteDetails d) {
  var h = 52.0;
  if (d.images.isNotEmpty) h += 124;
  h += (d.note.title.length / 18).ceil() * 22;
  if (!d.isChecklist) h += (d.note.body.length / 26).ceil().clamp(0, 8) * 21;
  final open = d.items.where((i) => !i.isChecked).length;
  h += open.clamp(0, 5) * 26;
  if (d.items.length > open) h += 22;
  if (d.labels.isNotEmpty || d.note.reminderAt != null) h += 34;
  return h;
}

/// A note on the home screen. Its glass is a [Hero] that grows into the
/// editor's page when the note opens.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.details,
    this.query = '',
    this.selected = false,
    this.footnote,
    this.onTap,
    this.onLongPress,
  });

  final NoteDetails details;

  /// Search text to highlight.
  final String query;
  final bool selected;

  /// Small text bottom-right (e.g. "6 days left" in trash).
  final String? footnote;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final note = details.note;
    final tint = note.tint.aurora;
    final hue = tint == AuroraTint.none ? null : p.tint(tint);
    final open = details.items.where((i) => !i.isChecked && i.content.trim().isNotEmpty).toList();
    final doneCount = details.items.where((i) => i.isChecked).length;
    final hasTitle = note.title.trim().isNotEmpty;
    final body = note.body.trim();
    final reminder = details.inTrash ? null : note.reminderAt;

    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        onLongPress: onLongPress,
        pressedScale: 0.965,
        semanticLabel: hasTitle || body.isNotEmpty || details.items.isNotEmpty ? null : 'Photo note',
        child: Stack(
          children: [
            Positioned.fill(
              child: Hero(
                tag: noteHeroTag(note.id),
                createRectTween: noteRectTween,
                child: GlassSurface(
                  borderRadius: Radii.lgAll,
                  blur: Blur.medium,
                  tint: tint,
                  tintStrength: 0.2,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (details.images.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Radii.lg - 5),
                      child: SizedBox(
                        height: 120,
                        child: NoteImage(path: details.images.first.path, decodeWidth: 480),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg - 2, Space.lg, Space.md + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTitle || note.isPinned)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: HighlightedText(note.title, query: query, maxLines: 2, style: text.titleMedium),
                            ),
                            if (note.isPinned) ...[
                              const SizedBox(width: Space.sm),
                              Icon(Icons.push_pin_rounded, size: 16, color: hue ?? p.textTertiary),
                            ],
                          ],
                        ),
                      if (!details.isChecklist && body.isNotEmpty) ...[
                        if (hasTitle) const SizedBox(height: 6),
                        HighlightedText(body, query: query, maxLines: 8, style: text.bodyMedium),
                      ],
                      if (details.isChecklist) ...[
                        if (hasTitle) const SizedBox(height: Space.sm),
                        for (final item in open.take(5))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                const _CheckDot(done: false),
                                const SizedBox(width: Space.sm + 2),
                                Expanded(
                                  child: HighlightedText(
                                    item.content,
                                    query: query,
                                    maxLines: 1,
                                    style: text.bodyMedium?.copyWith(color: p.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (open.length > 5)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, left: 28),
                            child: Text('+${open.length - 5} more', style: text.bodySmall),
                          ),
                        if (doneCount > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                const _CheckDot(done: true),
                                const SizedBox(width: Space.sm + 2),
                                Text(
                                  open.isEmpty ? 'All $doneCount done' : '$doneCount done',
                                  style: text.bodySmall?.copyWith(color: p.textTertiary),
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (!hasTitle && body.isEmpty && open.isEmpty && doneCount == 0 && details.images.isEmpty)
                        Text('Empty note', style: text.bodyMedium?.copyWith(color: p.textTertiary)),
                      if (details.labels.isNotEmpty || reminder != null || footnote != null) ...[
                        const SizedBox(height: Space.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (reminder != null) _ReminderPill(when: reminder),
                                  for (final l in details.labels) _MiniLabel(label: l),
                                ],
                              ),
                            ),
                            if (footnote != null)
                              Text(footnote!, style: text.bodySmall?.copyWith(color: p.textTertiary)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(child: IgnorePointer(child: _SelectionRing(selected: selected))),
          ],
        ),
      ),
    );
  }
}

class _SelectionRing extends StatelessWidget {
  const _SelectionRing({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return AnimatedOpacity(
      opacity: selected ? 1 : 0,
      duration: Motion.fast,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: Radii.lgAll,
                border: Border.all(color: p.blue, width: 2.2),
                color: p.blue.withValues(alpha: 0.08),
                boxShadow: [BoxShadow(color: p.blue.withValues(alpha: 0.45), blurRadius: 18)],
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: AnimatedScale(
              scale: selected ? 1 : 0.4,
              duration: Motion.base,
              curve: Motion.overshoot,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.blue,
                  boxShadow: [BoxShadow(color: p.blue.withValues(alpha: 0.6), blurRadius: 10)],
                ),
                child: Icon(Icons.check_rounded, size: 15, color: p.onBlue),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckDot extends StatelessWidget {
  const _CheckDot({required this.done});
  final bool done;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: done ? LinearGradient(colors: [p.green, Color.lerp(p.green, p.blue, 0.45)!]) : null,
        border: done ? null : Border.all(color: p.textTertiary, width: 1.5),
        boxShadow: done ? [BoxShadow(color: p.green.withValues(alpha: 0.45), blurRadius: 8)] : null,
      ),
      child: done ? Icon(Icons.check_rounded, size: 12, color: p.isDark ? const Color(0xFF02140D) : Colors.white) : null,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.hue, required this.child, this.strong = false});
  final Color hue;
  final Widget child;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: Radii.pillAll,
        color: hue.withValues(alpha: (p.isDark ? 0.16 : 0.12) * (strong ? 1.5 : 1)),
        border: Border.all(color: hue.withValues(alpha: strong ? 0.5 : 0.32), width: 0.8),
      ),
      child: child,
    );
  }
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel({required this.label});
  final NoteLabel label;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final tint = label.tint.aurora;
    final hue = p.tint(tint == AuroraTint.none ? AuroraTint.blue : tint);
    return _Pill(
      hue: hue,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: hue)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AuroraType.style(AuroraType.body, 11, FontWeight.w600, color: p.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReminderPill extends StatelessWidget {
  const _ReminderPill({required this.when});
  final DateTime when;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final past = when.isBefore(DateTime.now());
    return _Pill(
      hue: p.blue,
      strong: !past,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            past ? Icons.notifications_off_outlined : Icons.notifications_active_rounded,
            size: 12,
            color: past ? p.textTertiary : p.blue,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              FriendlyTime.reminder(when),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AuroraType.style(
                AuroraType.body,
                11,
                FontWeight.w600,
                color: past ? p.textTertiary : p.textSecondary,
              ).copyWith(decoration: past ? TextDecoration.lineThrough : null, decorationColor: p.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}
