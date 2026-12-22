import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Spacing scale (logical pixels).
abstract final class Space {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Corner radii. Glass looks best with generous, soft corners.
abstract final class Radii {
  static const double sm = 12;
  static const double md = 18;
  static const double lg = 24;
  static const double xl = 32;
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
}

/// Backdrop blur strengths (Gaussian sigma).
abstract final class Blur {
  static const double none = 0;
  static const double soft = 12;
  static const double medium = 20;
  static const double strong = 32;
}

/// Durations and curves used across the app, so motion feels like one system.
abstract final class Motion {
  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 480);
  static const Duration entrance = Duration(milliseconds: 620);
  static const Duration sweep = Duration(milliseconds: 950);

  /// Material 3 "emphasized" feel: quick start, long graceful settle.
  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve decelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve overshoot = Cubic(0.34, 1.56, 0.64, 1.0);
  static const Curve sweepCurve = Cubic(0.65, 0.0, 0.25, 1.0);

  /// Delay between items in a staggered list entrance.
  static const Duration stagger = Duration(milliseconds: 55);
}
