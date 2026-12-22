import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';

/// Text with every case-insensitive match of [query] lit up in green.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.query,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return Text(text, style: style, maxLines: maxLines, overflow: overflow);

    final p = AuroraPalette.of(context);
    final hit = (style ?? const TextStyle()).copyWith(
      color: p.textPrimary,
      backgroundColor: p.green.withValues(alpha: p.isDark ? 0.34 : 0.24),
    );
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final i = lower.indexOf(q, start);
      if (i < 0) break;
      if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
      spans.add(TextSpan(text: text.substring(i, i + q.length), style: hit));
      start = i + q.length;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
