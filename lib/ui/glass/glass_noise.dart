import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// A small tileable grain texture laid over every glass surface. Real
/// frosted glass is never perfectly smooth; the grain is what makes it read
/// as a physical material instead of a flat transparent box.
abstract final class GlassNoise {
  static ui.Image? image;

  static Future<void> ensure() async {
    if (image != null) return;
    const size = 96;
    final rnd = math.Random(7);
    final pixels = Uint8List(size * size * 4);
    for (var i = 0; i < size * size; i++) {
      final v = rnd.nextInt(256);
      pixels[i * 4] = v;
      pixels[i * 4 + 1] = v;
      pixels[i * 4 + 2] = v;
      pixels[i * 4 + 3] = 255;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      size,
      size,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    image = await completer.future;
  }
}
