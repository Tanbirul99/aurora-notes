import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../ui/glass/glass.dart';

/// A note photo from the app's private storage, decoded at display size.
class NoteImage extends StatelessWidget {
  const NoteImage({super.key, required this.path, this.decodeWidth = 900, this.fit = BoxFit.cover});

  final String path;
  final int decodeWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    if (kIsWeb) {
      return ColoredBox(
        color: p.glassFillBottom,
        child: Icon(Icons.image_outlined, color: p.textTertiary),
      );
    }
    return Image.file(
      File(path),
      fit: fit,
      cacheWidth: decodeWidth,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => ColoredBox(
        color: p.glassFillBottom,
        child: Icon(Icons.broken_image_outlined, color: p.textTertiary),
      ),
    );
  }
}

/// Full-screen photo with pinch-zoom. Returns true if the user removed it.
Future<bool?> showImageViewer(BuildContext context, String path, {bool canRemove = true}) {
  return Navigator.of(context).push<bool>(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      transitionDuration: Motion.base,
      reverseTransitionDuration: Motion.fast,
      pageBuilder: (context, _, _) => _ImageViewer(path: path, canRemove: canRemove),
      transitionsBuilder: (context, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(CurvedAnimation(parent: a, curve: Motion.emphasized)), child: child),
      ),
    ),
  );
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.path, required this.canRemove});
  final String path;
  final bool canRemove;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            maxScale: 5,
            child: Center(child: NoteImage(path: path, decodeWidth: 2000, fit: BoxFit.contain)),
          ),
        ),
        Positioned(
          top: mq.padding.top + Space.sm,
          left: Space.md,
          right: Space.md,
          child: Row(
            children: [
              GlassIconButton(icon: Icons.close_rounded, tooltip: 'Close', onPressed: () => Navigator.pop(context, false)),
              const Spacer(),
              if (canRemove)
                GlassIconButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Remove photo',
                  onPressed: () => Navigator.pop(context, true),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
