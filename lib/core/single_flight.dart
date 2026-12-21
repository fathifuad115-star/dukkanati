import 'dart:async';

/// Coalesces concurrent requests while preserving requests made mid-flight.
///
/// Callers share the same future. If another request arrives while [action] is
/// running, the action runs once more before that future completes.
final class SingleFlight<T> {
  Future<T>? _inFlight;
  bool _requestedAgain = false;

  Future<T> run(Future<T> Function() action) {
    _requestedAgain = true;
    final current = _inFlight;
    if (current != null) return current;

    final completer = Completer<T>();
    _inFlight = completer.future;
    unawaited(_drain(action, completer));
    return completer.future;
  }

  Future<void> _drain(
    Future<T> Function() action,
    Completer<T> completer,
  ) async {
    T? result;
    Object? lastError;
    StackTrace? lastStackTrace;

    do {
      _requestedAgain = false;
      try {
        result = await action();
        lastError = null;
        lastStackTrace = null;
      } catch (error, stackTrace) {
        lastError = error;
        lastStackTrace = stackTrace;
      }
    } while (_requestedAgain);

    _inFlight = null;
    if (lastError != null) {
      completer.completeError(lastError, lastStackTrace!);
    } else {
      completer.complete(result as T);
    }
  }
}
