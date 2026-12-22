import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../motion/pressable.dart';
import 'glass_surface.dart';

/// A glass pill for labels and filters. When selected, it fills with its
/// hue and glows; the change animates smoothly.
class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.label,
    this.selected = false,
    this.tint = AuroraTint.blue,
    this.icon,
    this.showDot = false,
    this.onTap,
  });

  final String label;
  final bool selected;
  final AuroraTint tint;
  final IconData? icon;

  /// A small glowing dot in the chip's hue (used for note labels).
  final bool showDot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final effectiveTint = tint == AuroraTint.none ? AuroraTint.blue : tint;
    final hue = p.tint(effectiveTint);

    return Pressable(
      onTap: onTap,
      pressedScale: 0.92,
      semanticLabel: label,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: selected ? 1.0 : 0.0),
        duration: Motion.base,
        curve: Motion.emphasized,
        builder: (context, v, _) {
          final fg = Color.lerp(p.textSecondary, p.textPrimary, v)!;
          return GlassSurface(
            borderRadius: Radii.pillAll,
            blur: Blur.soft,
            tint: effectiveTint,
            tintStrength: 0.04 + 0.28 * v,
            elevated: false,
            glowColor: v > 0.01 ? hue.withValues(alpha: (p.isDark ? 0.38 : 0.25) * v) : null,
            rimWidth: 1 + 0.3 * v,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showDot) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hue,
                      boxShadow: [BoxShadow(color: hue.withValues(alpha: 0.7), blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                ],
                if (icon != null) ...[
                  Icon(icon, size: 16, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: AuroraType.style(AuroraType.body, 13, FontWeight.w600, color: fg, letterSpacing: 0.1),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
