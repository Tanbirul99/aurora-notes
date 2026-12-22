import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import 'glass_button.dart';

/// On/off switch: a glass track; when on, it fills with lit blue and the
/// knob springs across.
class GlassSwitch extends StatelessWidget {
  const GlassSwitch({super.key, required this.value, required this.onChanged, this.semanticLabel});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    const w = 52.0, h = 30.0, knob = 24.0;
    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              },
        child: SizedBox(
          width: w + 8,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: Motion.base,
              curve: Motion.emphasized,
              width: w,
              height: h,
              decoration: value
                  ? blueSolidDecoration(p, Radii.pillAll, glow: 0.6)
                  : BoxDecoration(
                      borderRadius: Radii.pillAll,
                      color: p.glassFillTop,
                      border: Border.all(color: p.glassBorderLight.withValues(alpha: 0.5)),
                    ),
              child: AnimatedAlign(
                duration: Motion.base,
                curve: Motion.overshoot,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all((h - knob) / 2),
                  child: Container(
                    width: knob,
                    height: knob,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value ? Colors.white : p.textSecondary,
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6, offset: const Offset(0, 2))],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
