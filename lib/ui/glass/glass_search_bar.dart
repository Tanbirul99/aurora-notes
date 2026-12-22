import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import 'glass_surface.dart';

/// Pill search field. Focusing it warms the glass with green and lights a
/// soft halo around it.
class GlassSearchBar extends StatefulWidget {
  const GlassSearchBar({
    super.key,
    this.hint = 'Search your notes',
    this.onChanged,
    this.controller,
    this.trailing,
  });

  final String hint;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final Widget? trailing;

  @override
  State<GlassSearchBar> createState() => _GlassSearchBarState();
}

class _GlassSearchBarState extends State<GlassSearchBar> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _focus.hasFocus ? 1.0 : 0.0),
      duration: Motion.base,
      curve: Motion.emphasized,
      builder: (context, v, _) => GlassSurface(
        borderRadius: Radii.pillAll,
        blur: Blur.medium,
        tint: AuroraTint.green,
        tintStrength: 0.03 + 0.12 * v,
        elevated: v < 0.5,
        glowColor: v > 0.01 ? p.green.withValues(alpha: 0.32 * v) : null,
        padding: const EdgeInsets.only(left: 18, right: 6),
        child: SizedBox(
          height: 54,
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: Color.lerp(p.textTertiary, p.green, v), size: 22),
              const SizedBox(width: Space.md),
              Expanded(
                child: TextField(
                  focusNode: _focus,
                  controller: widget.controller,
                  onChanged: widget.onChanged,
                  style: text.bodyLarge,
                  cursorColor: p.green,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration.collapsed(
                    hintText: widget.hint,
                    hintStyle: text.bodyLarge?.copyWith(color: p.textTertiary),
                  ),
                ),
              ),
              ?widget.trailing,
            ],
          ),
        ),
      ),
    );
  }
}
