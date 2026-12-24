import 'dart:async';

class HandsFreeAutoStart {
  bool _running = false;
  int _runId = 0;

  bool get isRunning => _running;

  void cancel() {
    _runId++;
    _running = false;
  }

  Future<bool> run({
    required bool Function() isValid,
    Future<void> Function()? beforeStart,
    required Future<void> Function(int seconds) onCountdown,
    required Future<bool> Function() onStart,
    Duration minimumStepDuration = const Duration(milliseconds: 950),
  }) async {
    if (_running) return false;
    _running = true;
    final runId = ++_runId;
    bool isActive() => runId == _runId && isValid();

    try {
      await beforeStart?.call();
      if (!isActive()) return false;

      for (final seconds in const [3, 2, 1]) {
        if (!isActive()) return false;
        final stepStartedAt = DateTime.now();
        await onCountdown(seconds);
        if (!isActive()) return false;

        final remaining =
            minimumStepDuration -
            DateTime.now().difference(stepStartedAt);
        if (remaining > Duration.zero) {
          await Future<void>.delayed(remaining);
        }
        if (!isActive()) return false;
      }

      return await onStart();
    } finally {
      if (runId == _runId) _running = false;
    }
  }
}
