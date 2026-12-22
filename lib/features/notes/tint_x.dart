import '../../core/theme/aurora_palette.dart';
import '../../data/db/tables.dart';

extension NoteTintX on NoteTint {
  /// NoteTint and AuroraTint share the same order.
  AuroraTint get aurora => AuroraTint.values[index];

  String get label => const ['Clear', 'Green', 'Blue', 'Purple'][index];
}
