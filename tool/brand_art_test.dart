// Renders the app icon, splash mark and Play Store icon from the brand
// painter. Run with:
//   flutter test tool/brand_art_test.dart
// It overwrites the PNGs under android/app/src/main/res and store/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:aurora_notes/brand/aurora_mark.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _res = 'android/app/src/main/res';

Future<void> _png(String path, int px, void Function(Canvas c, Size s) paint) async {
  final recorder = ui.PictureRecorder();
  final size = Size.square(px.toDouble());
  paint(Canvas(recorder, Offset.zero & size), size);
  final image = await recorder.endRecording().toImage(px, px);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path)..parent.createSync(recursive: true);
  file.writeAsBytesSync(data!.buffer.asUint8List());
}

void _layer(Canvas c, Size s, MarkLayer layer) => AuroraMarkPainter(layer: layer).paint(c, s);

/// Classic (pre-Android 8) launcher icon: the finished mark on a rounded
/// square with a little breathing room.
void _legacy(Canvas c, Size s) {
  final inset = s.width * 0.06;
  final r = RRect.fromRectAndRadius(
    Rect.fromLTWH(inset, inset, s.width - inset * 2, s.height - inset * 2),
    Radius.circular(s.width * 0.22),
  );
  c.save();
  c.clipRRect(r);
  c.translate(inset, inset);
  const AuroraMarkPainter().paint(c, Size(s.width - inset * 2, s.height - inset * 2));
  c.restore();
}

void main() {
  const densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

  test('render icons and splash', () async {
    for (final MapEntry(key: dpi, value: k) in densities.entries) {
      // Adaptive icon layers: 108dp.
      final layer = (108 * k).round();
      await _png('$_res/mipmap-$dpi/ic_launcher_background.png', layer, (c, s) => _layer(c, s, MarkLayer.background));
      await _png('$_res/mipmap-$dpi/ic_launcher_foreground.png', layer, (c, s) => _layer(c, s, MarkLayer.foreground));
      await _png('$_res/mipmap-$dpi/ic_launcher_monochrome.png', layer, (c, s) => _layer(c, s, MarkLayer.monochrome));
      // Legacy icon: 48dp.
      await _png('$_res/mipmap-$dpi/ic_launcher.png', (48 * k).round(), _legacy);
      // Pre-Android 12 splash: the mark in a 160dp circle, like Android 12+.
      await _png('$_res/drawable-$dpi/splash_mark.png', (160 * k).round(), (c, s) {
        c.save();
        c.clipPath(Path()..addOval(Offset.zero & s));
        AuroraMarkPainter().paint(c, s);
        c.restore();
      });
    }
    // Play Store icon: 512×512, full square (Google Play rounds it).
    await _png('store/icon-512.png', 512, (c, s) => const AuroraMarkPainter().paint(c, s));
  });

  test('render a launcher preview sheet (for review, not shipped)', () async {
    final dir = Platform.environment['ART_PREVIEW_DIR'];
    if (dir == null) return;
    await _png('$dir/icon-preview.png', 720, (c, s) {
      c.drawRect(const Rect.fromLTWH(0, 0, 720, 360), Paint()..color = const Color(0xFFF2F2F2));
      c.drawRect(const Rect.fromLTWH(0, 360, 720, 360), Paint()..color = const Color(0xFF15171A));
      for (var row = 0; row < 2; row++) {
        final y = 60.0 + row * 360;
        // Circle mask, squircle mask, themed (monochrome) icon.
        for (var i = 0; i < 3; i++) {
          final rect = Rect.fromLTWH(60.0 + i * 220, y, 200, 200);
          c.save();
          final path = i == 1
              ? (Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(64))))
              : (Path()..addOval(rect));
          c.clipPath(path);
          // A launcher shows the middle 72/108 of each layer, so enlarge 1.5×.
          final layerRect = rect.inflate(50);
          c.translate(layerRect.left, layerRect.top);
          if (i < 2) {
            _layer(c, layerRect.size, MarkLayer.background);
            _layer(c, layerRect.size, MarkLayer.foreground);
          } else {
            c.drawRect(Offset.zero & layerRect.size, Paint()..color = row == 0 ? const Color(0xFFD7E8FF) : const Color(0xFF2A3245));
            c.saveLayer(Offset.zero & layerRect.size, Paint()..colorFilter = ColorFilter.mode(row == 0 ? const Color(0xFF26407A) : const Color(0xFFBFD2FF), BlendMode.srcIn));
            _layer(c, layerRect.size, MarkLayer.monochrome);
            c.restore();
          }
          c.restore();
        }
      }
    });
  });
}
