/// Undo/redo stacks of whole-state snapshots. Typing is grouped by the
/// caller (it pushes a snapshot when the user pauses), so one undo step
/// removes a burst of typing rather than a single letter.
class EditHistory<T> {
  EditHistory({this.limit = 100});

  final int limit;
  final _undo = <T>[];
  final _redo = <T>[];
  T? _current;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void reset(T state) {
    _undo.clear();
    _redo.clear();
    _current = state;
  }

  /// Records [state] as the newest step. Identical states are ignored.
  void push(T state) {
    if (state == _current) return;
    final current = _current;
    if (current != null) _undo.add(current);
    if (_undo.length > limit) _undo.removeAt(0);
    _current = state;
    _redo.clear();
  }

  T? undo() {
    if (_undo.isEmpty) return null;
    _redo.add(_current as T);
    return _current = _undo.removeLast();
  }

  T? redo() {
    if (_redo.isEmpty) return null;
    _undo.add(_current as T);
    return _current = _redo.removeLast();
  }
}
