import 'package:flutter/painting.dart';

extension ColorShade on Color {
  /// Mixes towards white. [amount] is 0..1.
  Color lighten(double amount) => Color.lerp(this, const Color(0xFFFFFFFF), amount)!;

  /// Mixes towards black. [amount] is 0..1.
  Color darken(double amount) => Color.lerp(this, const Color(0xFF000000), amount)!;
}
