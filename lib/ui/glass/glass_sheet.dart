import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import 'glass_surface.dart';

/// Opens a floating frosted-glass bottom sheet. The page behind is blurred
/// through the sheet and dimmed by a tinted scrim.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final p = AuroraPalette.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: p.isDark
        ? const Color(0xFF000000).withValues(alpha: 0.38)
        : const Color(0xFF0A1F18).withValues(alpha: 0.16),
    builder: (ctx) => GlassSheetFrame(child: builder(ctx)),
  );
}

class GlassSheetFrame extends StatelessWidget {
  const GlassSheetFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.sm,
        0,
        Space.sm,
        Space.sm + mq.viewInsets.bottom + mq.padding.bottom,
      ),
      child: GlassSurface(
        borderRadius: Radii.xlAll,
        blur: Blur.strong,
        tintStrength: 0,
        padding: const EdgeInsets.fromLTRB(Space.xl, Space.md, Space.xl, Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: Radii.pillAll,
                  color: p.textTertiary.withValues(alpha: 0.5),
                ),
              ),
            ),
            const SizedBox(height: Space.lg),
            child,
          ],
        ),
      ),
    );
  }
}
