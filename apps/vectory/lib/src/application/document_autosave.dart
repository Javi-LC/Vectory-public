import 'dart:async';

import '../core/model/vectory_document.dart';
import 'editor_controller.dart';

/// Schedules recovery snapshots after committed edits, never preview frames.
/// Manual saves and recovery drafts have separate ownership and semantics.
final class DocumentAutosave {
  DocumentAutosave(
    this.controller, {
    this.quietPeriod = const Duration(seconds: 2),
    this.maximumWait = const Duration(seconds: 10),
    bool saveInitial = false,
  }) {
    controller.addListener(_changed);
    if (saveInitial) _changed();
  }

  final EditorController controller;
  final Duration quietPeriod;
  final Duration maximumWait;
  Timer? _quietTimer;
  Timer? _maximumTimer;
  VectoryDocument? _scheduled;
  VectoryDocument? _failed;
  Future<bool>? _pending;
  bool _disposed = false;
  bool _paused = false;

  void _cancelTimers() {
    _quietTimer?.cancel();
    _maximumTimer?.cancel();
    _quietTimer = _maximumTimer = null;
  }

  void _changed() {
    if (_disposed ||
        _paused ||
        _pending != null ||
        controller.recoveryPhase == RecoveryPhase.saving) {
      return;
    }
    if (!controller.needsRecovery) {
      _cancelTimers();
      _scheduled = null;
      return;
    }
    if (controller.isBusy || controller.isDragging) {
      _quietTimer?.cancel();
      _quietTimer = null;
      return;
    }
    final snapshot = controller.committedDocument;
    if (identical(_failed, snapshot)) return;
    if (identical(_scheduled, snapshot) && _quietTimer?.isActive == true) {
      return;
    }
    _scheduled = snapshot;
    _quietTimer?.cancel();
    _quietTimer = Timer(quietPeriod, _attempt);
    _maximumTimer ??= Timer(maximumWait, _attempt);
  }

  void _attempt() {
    _cancelTimers();
    if (_disposed || _paused || controller.isBusy || controller.isDragging) {
      return;
    }
    unawaited(_persist());
  }

  Future<bool> _persist({bool allowGesture = false}) {
    if (_pending case final pending?) return pending;
    final snapshot = controller.committedDocument;
    final completer = Completer<bool>();
    _pending = completer.future;
    () async {
      final success = await controller.writeRecovery(
        allowGesture: allowGesture,
      );
      _failed = success ? null : snapshot;
      _pending = null;
      completer.complete(success);
      if (!_disposed) _changed();
    }();
    return completer.future;
  }

  /// Best effort on lifecycle changes; an OS process kill cannot await this.
  /// If a gesture is active, save its preceding committed snapshot only.
  Future<bool> flush() async {
    _cancelTimers();
    if (_disposed || _paused) return false;
    if (_pending case final pending?) await pending;
    if (_disposed || _paused) return false;
    if (!controller.needsRecovery) return true;
    // Busy means deferred, not a failed write. The completion notification
    // schedules this same snapshot once the other operation has finished.
    if (controller.isBusy || controller.recoveryPhase == RecoveryPhase.saving) {
      return false;
    }
    _failed = null;
    return _persist(allowGesture: true);
  }

  /// Stops new writes and waits for the accepted write before explicit discard.
  Future<void> pause() async {
    _paused = true;
    _cancelTimers();
    if (_pending case final pending?) await pending;
  }

  void resume() {
    if (_disposed) return;
    _paused = false;
    _changed();
  }

  void dispose() {
    _disposed = true;
    _cancelTimers();
    controller.removeListener(_changed);
  }
}
