import 'package:material_ui/material_ui.dart';

/// Shared by a note card's glass and the editor's glass page, so opening a
/// note morphs the card into the page.
String noteHeroTag(int id) => 'note-glass-$id';

/// Straight-line morph (the default Material arc looks odd for big panels).
Tween<Rect?> noteRectTween(Rect? begin, Rect? end) => RectTween(begin: begin, end: end);
