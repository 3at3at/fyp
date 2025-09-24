import 'dart:async';

class StatsEvents {
  static final StreamController<void> _controller =
      StreamController<void>.broadcast();

  static Stream<void> get onChanged => _controller.stream;

  static void notifyChanged() {
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }
}


