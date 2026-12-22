import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../motion/pressable.dart';
import '../transitions/theme_sweep.dart';
import 'glass_button.dart';
import 'glass_surface.dart';

/// Sun / moon switch. The blue thumb slides over with a little overshoot,
/// and the new theme sweeps out from the switch.
class GlassThemeToggle extends StatelessWidget {
  const GlassThemeToggle({super.key});

  static const double _w = 66;
  static const double _h = 38;
  static const double _thumb = 30;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final isDark = p.isDark;
    return Builder(
      builder: (ctx) => Pressable(
        semanticLabel: isDark ? 'Switch to light mode' : 'Switch to dark mode',
        pressedScale: 0.92,
        onTap: () => AuroraThemeSweep.of(ctx).toggle(AuroraThemeSweep.originOf(ctx)),
        // 48dp tall touch area around the slimmer track.
        child: SizedBox(
          height: 48,
          child: Center(
            child: GlassSurface(
              borderRadius: Radii.pillAll,
              blur: Blur.soft,
              elevated: false,
              child: SizedBox(
                width: _w,
                height: _h,
                child: Stack(
                  children: [
                    // Faint icons in the track.
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(Icons.wb_sunny_rounded, size: 15, color: p.textTertiary),
                            Icon(Icons.nights_stay_rounded, size: 15, color: p.textTertiary),
                          ],
                        ),
                      ),
                    ),
                    AnimatedAlign(
                      alignment: isDark ? Alignment.centerRight : Alignment.centerLeft,
                      duration: Motion.slow,
                      curve: Motion.overshoot,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: DecoratedBox(
                          decoration: blueSolidDecoration(p, Radii.pillAll, glow: 0.7),
                          child: DecoratedBox(
                            decoration: blueGlossDecoration(Radii.pillAll),
                            position: DecorationPosition.foreground,
                            child: SizedBox.square(
                              dimension: _thumb,
                              child: AnimatedSwitcher(
                                duration: Motion.base,
                                transitionBuilder: (child, a) => RotationTransition(
                                  turns: Tween(begin: 0.6, end: 1.0).animate(a),
                                  child: ScaleTransition(scale: a, child: child),
                                ),
                                child: Icon(
                                  isDark ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded,
                                  key: ValueKey(isDark),
                                  size: 17,
                                  color: p.onBlue,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
