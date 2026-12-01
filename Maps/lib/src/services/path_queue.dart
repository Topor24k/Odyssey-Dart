/// Binary min heap for a weighted shortest-path search.
class PathQueue {
  final _heap = <(double, int)>[];
  bool get isNotEmpty => _heap.isNotEmpty;
  void add((double, int) value) {
    _heap.add(value);
    var i = _heap.length - 1;
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (_heap[parent].$1 <= value.$1) break;
      _heap[i] = _heap[parent];
      i = parent;
    }
    _heap[i] = value;
  }

  (double, int) remove() {
    final first = _heap.first, last = _heap.removeLast();
    if (_heap.isEmpty) return first;
    var i = 0;
    while (i * 2 + 1 < _heap.length) {
      var child = i * 2 + 1;
      if (child + 1 < _heap.length && _heap[child + 1].$1 < _heap[child].$1) {
        child++;
      }
      if (last.$1 <= _heap[child].$1) break;
      _heap[i] = _heap[child];
      i = child;
    }
    _heap[i] = last;
    return first;
  }
}
