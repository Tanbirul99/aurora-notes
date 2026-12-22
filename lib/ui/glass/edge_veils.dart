import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';

/// Soft fades under the status bar and the navigation bar, so content
/// scrolling edge-to-edge melts away instead of colliding with the clock,
/// battery and nav buttons. Place above the scroll view, below floating
/// chrome (header, dock).
class EdgeVeils extends StatelessWidget {
  const EdgeVeils({super.key, this.bottomExtra = 0});

  /// Extra height for the bottom fade (e.g. to sit behind a floating dock).
  final double bottomExtra;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final base = p.background;
    final strength = p.isDark ? 0.92 : 0.85;

    Widget veil({required bool top, required double height}) => IgnorePointer(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [
              base.withValues(alpha: strength),
              base.withValues(alpha: strength * 0.55),
              base.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
      ),
    );

    return Stack(
      children: [
        Positioned(top: 0, left: 0, right: 0, child: veil(top: true, height: pad.top + 28)),
        if (pad.bottom + bottomExtra > 0)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: veil(top: false, height: pad.bottom + bottomExtra + 24),
          ),
      ],
    );
  }
}
