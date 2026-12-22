import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import 'glass_surface.dart';

/// Text filled with the green-blue-purple aurora gradient.
class AuroraGradientText extends StatelessWidget {
  const AuroraGradientText(this.text, {super.key, this.style, this.textAlign, this.maxLines});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: p.isDark ? p.spectrum : [p.green, p.blue, p.purple],
      ).createShader(bounds),
      child: Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        softWrap: maxLines != 1,
        overflow: maxLines == null ? null : TextOverflow.fade,
      ),
    );
  }
}

/// Floating glass "island" header pinned under the status bar. Content
/// scrolling beneath it is blurred through the glass.
class GlassHeader extends StatelessWidget {
  const GlassHeader({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
  });

  final Widget title;
  final Widget? leading;
  final List<Widget> actions;

  static const double height = 64;

  /// Total space the header occupies from the top of the screen.
  static double extentOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top + Space.sm + height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.md,
        MediaQuery.paddingOf(context).top + Space.sm,
        Space.md,
        0,
      ),
      child: GlassSurface(
        borderRadius: Radii.xlAll,
        blur: Blur.strong,
        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              if (leading != null) leading! else const SizedBox(width: Space.sm),
              const SizedBox(width: Space.sm),
              Expanded(child: title),
              for (final a in actions) ...[a, const SizedBox(width: Space.xs + 2)],
            ],
          ),
        ),
      ),
    );
  }
}
