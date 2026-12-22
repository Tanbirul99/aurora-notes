import 'package:aurora_notes/features/editor/edit_history.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('undo and redo walk the history; new edits clear redo', () {
    final h = EditHistory<String>()..reset('a');
    h.push('ab');
    h.push('abc');
    expect(h.undo(), 'ab');
    expect(h.undo(), 'a');
    expect(h.canUndo, isFalse);
    expect(h.redo(), 'ab');
    h.push('abX');
    expect(h.canRedo, isFalse);
    expect(h.undo(), 'ab');
  });

  test('duplicate pushes are ignored and the limit is kept', () {
    final h = EditHistory<int>(limit: 3)..reset(0);
    h.push(0);
    expect(h.canUndo, isFalse);
    for (var i = 1; i <= 10; i++) {
      h.push(i);
    }
    var steps = 0;
    while (h.undo() != null) {
      steps++;
    }
    expect(steps, 3);
  });
}
