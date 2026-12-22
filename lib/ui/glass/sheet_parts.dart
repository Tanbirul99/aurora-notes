import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../motion/pressable.dart';
import 'glass_header.dart';
import 'glass_surface.dart';

/// Title row used at the top of glass sheets.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuroraGradientText(title, style: text.headlineSmall),
          if (subtitle != null) ...[
            const SizedBox(height: Space.xs),
            Text(subtitle!, style: text.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// One tappable row in a sheet: glass icon bubble, label, optional detail.
class SheetAction extends StatelessWidget {
  const SheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.tint = AuroraTint.none,
    this.destructive = false,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final VoidCallback onTap;
  final AuroraTint tint;

  /// Permanent actions are marked in purple (the app's "danger" hue).
  final bool destructive;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final effectiveTint = destructive ? AuroraTint.purple : tint;
    final iconColor = effectiveTint == AuroraTint.none ? p.textPrimary : p.tint(effectiveTint);
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Pressable(
        onTap: enabled ? onTap : null,
        pressedScale: 0.97,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              GlassSurface(
                borderRadius: Radii.pillAll,
                blur: Blur.none,
                elevated: false,
                tint: effectiveTint,
                tintStrength: effectiveTint == AuroraTint.none ? 0 : 0.18,
                child: SizedBox.square(dimension: 42, child: Icon(icon, size: 20, color: iconColor)),
              ),
              const SizedBox(width: Space.lg),
              Expanded(
                child: Text(
                  label,
                  style: text.titleSmall?.copyWith(color: destructive ? p.purple : p.textPrimary),
                ),
              ),
              if (detail != null) Text(detail!, style: text.bodySmall?.copyWith(color: p.textTertiary)),
            ],
          ),
        ),
      ),
    );
  }
}
