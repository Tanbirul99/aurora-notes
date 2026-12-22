import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import 'glass_button.dart';
import 'glass_surface.dart';

/// A floating glass message near the bottom of the screen, with an optional
/// action such as "Undo". Lives in the root overlay, so it survives leaving
/// a screen (e.g. "Note archived" after closing the editor).
abstract final class GlassToast {
  static _ToastState? _active;

  static void show(
    BuildContext context,
    String message, {
    IconData icon = Icons.check_circle_rounded,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    // Longer when there is something to undo.
    final shownFor = duration ?? Duration(seconds: actionLabel == null ? 3 : 6);
    final overlay = Overlay.of(context, rootOverlay: true);
    _active?._removeNow();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Toast(
        message: message,
        icon: icon,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: shownFor,
        onGone: () {
          if (entry.mounted) entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.icon,
    required this.duration,
    required this.onGone,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.slow,
    reverseDuration: Motion.base,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Motion.overshoot,
    reverseCurve: Curves.easeIn,
  );
  Timer? _timer;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    GlassToast._active = this;
    _c.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_gone || !mounted) return;
    _timer?.cancel();
    await _c.reverse();
    _removeNow();
  }

  void _removeNow() {
    if (_gone) return;
    _gone = true;
    _timer?.cancel();
    if (GlassToast._active == this) GlassToast._active = null;
    widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final mq = MediaQuery.of(context);
    return Positioned(
      left: Space.lg,
      right: Space.lg,
      bottom: mq.padding.bottom + mq.viewInsets.bottom + 92,
      child: AnimatedBuilder(
        animation: _t,
        builder: (context, child) => Opacity(
          opacity: _c.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - _t.value) * 40),
            child: Transform.scale(scale: 0.9 + 0.1 * _t.value, child: child),
          ),
        ),
        child: Dismissible(
          key: const ValueKey('toast'),
          direction: DismissDirection.horizontal,
          onDismissed: (_) => _removeNow(),
          child: GlassSurface(
            borderRadius: Radii.pillAll,
            blur: Blur.strong,
            padding: const EdgeInsets.only(left: Space.lg, right: Space.xs),
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  Icon(widget.icon, color: p.green, size: 20),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Text(
                      widget.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: p.textPrimary),
                    ),
                  ),
                  if (widget.actionLabel != null)
                    GlassButton(
                      label: widget.actionLabel!,
                      variant: GlassButtonVariant.ghost,
                      compact: true,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        widget.onAction?.call();
                        _dismiss();
                      },
                    )
                  else
                    const SizedBox(width: Space.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
