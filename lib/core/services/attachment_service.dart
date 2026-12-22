import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Picks photos from the gallery or camera and keeps a private copy inside
/// the app, so notes keep their images even if the original is deleted.
/// Not available in the browser preview.
class AttachmentService {
  /// [directory] overrides where photos live (tests use a temp folder).
  AttachmentService({this._directory});

  final Future<Directory> Function()? _directory;
  final _picker = ImagePicker();

  bool get isSupported => !kIsWeb;

  Future<Directory> _dir() async {
    final dir = _directory != null
        ? await _directory()
        : Directory(p.join((await getApplicationDocumentsDirectory()).path, 'attachments'));
    await dir.create(recursive: true);
    return dir;
  }

  String _name(String ext) => 'img_${DateTime.now().microsecondsSinceEpoch}$ext';

  Future<String?> pick(ImageSource source) async {
    if (!isSupported) return null;
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 88,
    );
    if (picked == null) return null;
    final ext = p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
    final dest = p.join((await _dir()).path, _name(ext));
    await picked.saveTo(dest);
    return dest;
  }

  /// A photo's bytes, or null if the file is gone.
  Future<Uint8List?> readBytes(String path) async {
    if (!isSupported) return null;
    final f = File(path);
    return await f.exists() ? f.readAsBytes() : null;
  }

  /// Stores [bytes] as a new photo (used when restoring a backup).
  Future<String?> saveBytes(Uint8List bytes, {String ext = '.jpg'}) async {
    if (!isSupported) return null;
    final dest = p.join((await _dir()).path, _name(ext));
    await File(dest).writeAsBytes(bytes, flush: true);
    return dest;
  }

  Future<void> deleteFiles(Iterable<String> paths) async {
    if (!isSupported) return;
    for (final path in paths) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (e) {
        debugPrint('Could not delete $path: $e');
      }
    }
  }
}
