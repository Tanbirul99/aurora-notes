import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/color_x.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../motion/pressable.dart';
import 'glass_surface.dart';

enum GlassButtonVariant {
  /// Solid luminous blue, the main action on a screen.
  filled,

  /// Blue-tinted glass, a secondary action.
  glass,

  /// Text only, a tertiary action.
  ghost,
}

/// Decoration for anything solid blue: a lit gradient, a glow beneath it and
/// a glossy highlight on top. Shared by buttons, the FAB and selection pills.
BoxDecoration blueSolidDecoration(AuroraPalette p, BorderRadius radius, {double glow = 1}) {
  return BoxDecoration(
    borderRadius: radius,
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [p.blue.lighten(0.18), p.blue, p.blue.darken(0.14)],
    ),
    boxShadow: glow <= 0
        ? null
        : [
            BoxShadow(
              color: p.blue.withValues(alpha: (p.isDark ? 0.5 : 0.35) * glow),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
  );
}

BoxDecoration blueGlossDecoration(BorderRadius radius) {
  return BoxDecoration(
    borderRadius: radius,
    border: Border.all(color: const Color(0x40FFFFFF), width: 1),
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.center,
      colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
    ),
  );
}

/// Solid lit blue that flares brighter while its [Pressable] is held.
class PressGlow extends StatelessWidget {
  const PressGlow({super.key, required this.radius, required this.child, this.enabled = true});

  final BorderRadius radius;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final press = Pressable.pressOf(context) ?? const AlwaysStoppedAnimation(0.0);
    return AnimatedBuilder(
      animation: press,
      builder: (context, child) {
        final v = press.value.clamp(0.0, 1.2);
        final base = blueSolidDecoration(p, radius, glow: enabled ? 1 + 0.9 * v : 0);
        return DecoratedBox(
          decoration: base.copyWith(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.blue.lighten(0.18 + 0.1 * v), p.blue.lighten(0.06 * v), p.blue.darken(0.14 - 0.08 * v)],
            ),
          ),
          child: DecoratedBox(decoration: blueGlossDecoration(radius), position: DecorationPosition.foreground, child: child),
        );
      },
      child: child,
    );
  }
}

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = GlassButtonVariant.filled,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final GlassButtonVariant variant;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final enabled = onPressed != null;
    final height = compact ? 40.0 : 52.0;
    final hPad = compact ? Space.lg : Space.xl;

    final fg = switch (variant) {
      GlassButtonVariant.filled => p.onBlue,
      _ => p.isDark ? p.blue.lighten(0.3) : p.blue,
    };

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: compact ? 18 : 20, color: fg),
          const SizedBox(width: Space.sm),
        ],
        Text(
          label,
          style: AuroraType.style(AuroraType.body, compact ? 14 : 15, FontWeight.w700, color: fg, letterSpacing: 0.1),
        ),
      ],
    );

    final body = SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        child: row,
      ),
    );

    final Widget surface = switch (variant) {
      GlassButtonVariant.filled => PressGlow(
        enabled: enabled,
        radius: Radii.pillAll,
        child: body,
      ),
      GlassButtonVariant.glass => GlassSurface(
        borderRadius: Radii.pillAll,
        blur: Blur.soft,
        tint: AuroraTint.blue,
        tintStrength: 0.16,
        elevated: false,
        child: body,
      ),
      GlassButtonVariant.ghost => body,
    };

    return AnimatedOpacity(
      opacity: enabled ? 1 : 0.4,
      duration: Motion.fast,
      child: Pressable(onTap: onPressed, semanticLabel: label, child: surface),
    );
  }
}

/// Round glass button holding one icon. With [filled] it turns solid blue.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.filled = false,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final iconWidget = Icon(icon, size: size * 0.48, color: filled ? p.onBlue : p.textPrimary);
    final Widget surface = filled
        ? PressGlow(
            radius: Radii.pillAll,
            child: SizedBox.square(dimension: size, child: Center(child: iconWidget)),
          )
        : GlassSurface(
            borderRadius: Radii.pillAll,
            blur: Blur.soft,
            elevated: false,
            child: SizedBox.square(dimension: size, child: Center(child: iconWidget)),
          );
    final target = size < 48 ? 48.0 : size;
    return Pressable(
      onTap: onPressed,
      pressedScale: 0.88,
      semanticLabel: tooltip,
      // The glass stays [size]; the touch area is at least 48dp.
      child: SizedBox.square(dimension: target, child: Center(child: surface)),
    );
  }
}
