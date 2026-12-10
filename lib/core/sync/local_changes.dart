import 'dart:async';

/// Emits after every local write so the sync controller can schedule a (debounced) sync.
class LocalChanges {
  final _controller = StreamController<void>.broadcast();

  Stream<void> get stream => _controller.stream;

  void notify() {
    if (!_controller.isClosed) _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}
