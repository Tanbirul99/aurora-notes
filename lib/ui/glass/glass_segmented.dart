import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../motion/pressable.dart';
import 'glass_button.dart';
import 'glass_surface.dart';

class GlassSegment<T> {
  const GlassSegment(this.value, this.label, this.icon);
  final T value;
  final String label;
  final IconData icon;
}

/// Glass track with a blue pill that glides to the selected segment.
/// [onChanged] also receives the tapped segment's context (for effects that
/// start from the tap position, like the theme sweep).
class GlassSegmented<T> extends StatelessWidget {
  const GlassSegmented({super.key, required this.segments, required this.selected, required this.onChanged});

  final List<GlassSegment<T>> segments;
  final T selected;
  final void Function(T value, BuildContext segmentContext) onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final index = segments.indexWhere((s) => s.value == selected);
    return GlassSurface(
      borderRadius: Radii.pillAll,
      blur: Blur.soft,
      elevated: false,
      child: LayoutBuilder(
        builder: (context, c) {
          // The thumb sits 5dp inside the track; each segment's touch area
          // fills the full 52dp height.
          const inset = 5.0;
          final w = (c.maxWidth - inset * 2) / segments.length;
          return SizedBox(
            height: 52,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: Motion.slow,
                  curve: Motion.overshoot,
                  left: inset + w * (index < 0 ? 0 : index),
                  top: inset,
                  bottom: inset,
                  width: w,
                  child: AnimatedOpacity(
                    opacity: index < 0 ? 0 : 1,
                    duration: Motion.fast,
                    child: DecoratedBox(
                      decoration: blueSolidDecoration(p, Radii.pillAll, glow: 0.6),
                      child: DecoratedBox(
                        decoration: blueGlossDecoration(Radii.pillAll),
                        position: DecorationPosition.foreground,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: inset),
                  child: Row(
                    children: [
                      for (var i = 0; i < segments.length; i++)
                        Expanded(
                          child: Builder(
                            builder: (segCtx) {
                              final active = i == index;
                              final fg = active ? p.onBlue : p.textSecondary;
                              return Pressable(
                                pressedScale: 0.94,
                                semanticLabel: segments[i].label,
                                onTap: () => onChanged(segments[i].value, segCtx),
                                // Fills the segment, so the label sits centred and
                                // the whole 52dp height is tappable.
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  // Large text shrinks to fit rather than clipping.
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: AnimatedDefaultTextStyle(
                                      duration: Motion.base,
                                      style: AuroraType.style(AuroraType.body, 13, FontWeight.w700, color: fg),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(segments[i].icon, size: 16, color: fg),
                                          const SizedBox(width: 6),
                                          Text(segments[i].label),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
