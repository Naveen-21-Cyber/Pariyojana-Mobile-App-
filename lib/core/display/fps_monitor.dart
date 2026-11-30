import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'display_mode_service.dart';

/// Immutable snapshot of live frame rendering performance and display frequency.
@immutable
class FpsMetrics {
  final double fps;
  final double displayHz;
  final double frameTimeMs;
  final double buildTimeMs;
  final double rasterTimeMs;
  final double budgetMs;
  final double jankPercent;
  final int totalFramesSampled;

  const FpsMetrics({
    required this.fps,
    required this.displayHz,
    required this.frameTimeMs,
    required this.buildTimeMs,
    required this.rasterTimeMs,
    required this.budgetMs,
    required this.jankPercent,
    required this.totalFramesSampled,
  });

  const FpsMetrics.initial()
      : fps = 0.0,
        displayHz = 60.0,
        frameTimeMs = 0.0,
        buildTimeMs = 0.0,
        rasterTimeMs = 0.0,
        budgetMs = 16.67,
        jankPercent = 0.0,
        totalFramesSampled = 0;

  bool get isHighRefreshRate => displayHz >= 89.0;
  bool get isFullSpeed => fps >= (displayHz * 0.90);
}

/// Provider controlling visibility of the floating live FPS HUD badge.
final fpsOverlayVisibleProvider = StateProvider<bool>((ref) => false);

/// StateNotifier that listens to Flutter's native [FrameTiming] pipeline
/// to compute accurate, real-time FPS and thread latency metrics.
class FpsMonitorNotifier extends StateNotifier<FpsMetrics> {
  FpsMonitorNotifier() : super(const FpsMetrics.initial()) {
    _initDisplayHz();
  }

  bool _isListening = false;
  final Queue<FrameTiming> _timingWindow = Queue<FrameTiming>();
  static const int _maxWindowSize = 60;
  DateTime _lastEmitTime = DateTime.now();
  int _jankCount = 0;
  int _totalCount = 0;
  double _activeHz = 60.0;

  Future<void> _initDisplayHz() async {
    _activeHz = await DisplayModeService.getActiveRefreshRate();
    if (mounted) {
      state = FpsMetrics(
        fps: _activeHz,
        displayHz: _activeHz,
        frameTimeMs: DisplayModeService.frameBudgetMsForHz(_activeHz),
        buildTimeMs: 0.0,
        rasterTimeMs: 0.0,
        budgetMs: DisplayModeService.frameBudgetMsForHz(_activeHz),
        jankPercent: 0.0,
        totalFramesSampled: 0,
      );
    }
  }

  /// Refreshes display Hz directly from platform.
  Future<void> refreshDisplayHz() async {
    _activeHz = await DisplayModeService.getActiveRefreshRate();
    _recomputeMetrics();
  }

  /// Starts listening to frame timings. Zero overhead when stopped.
  void start() {
    if (_isListening) return;
    _isListening = true;
    _timingWindow.clear();
    _jankCount = 0;
    _totalCount = 0;
    WidgetsBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Stops frame timings listener.
  void stop() {
    if (!_isListening) return;
    _isListening = false;
    WidgetsBinding.instance.removeTimingsCallback(_onTimings);
    _timingWindow.clear();
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!mounted || !_isListening) return;

    for (final timing in timings) {
      _timingWindow.addLast(timing);
      _totalCount++;
      final budgetMicros = (DisplayModeService.frameBudgetMsForHz(_activeHz) * 1000).toInt();
      if (timing.totalSpan.inMicroseconds > budgetMicros) {
        _jankCount++;
      }
      if (_timingWindow.length > _maxWindowSize) {
        _timingWindow.removeFirst();
      }
    }

    final now = DateTime.now();
    // Throttle UI notification to at most ~4 times per second to prevent Flutter rebuild churn
    if (now.difference(_lastEmitTime).inMilliseconds >= 250) {
      _lastEmitTime = now;
      _recomputeMetrics();
    }
  }

  void _recomputeMetrics() {
    if (_timingWindow.isEmpty) return;

    int totalSpanMicros = 0;
    int buildMicros = 0;
    int rasterMicros = 0;

    for (final t in _timingWindow) {
      totalSpanMicros += t.totalSpan.inMicroseconds;
      buildMicros += t.buildDuration.inMicroseconds;
      rasterMicros += t.rasterDuration.inMicroseconds;
    }

    final count = _timingWindow.length;
    final avgSpanMs = (totalSpanMicros / count) / 1000.0;
    final avgBuildMs = (buildMicros / count) / 1000.0;
    final avgRasterMs = (rasterMicros / count) / 1000.0;

    // Calculate rolling FPS based on frame interval
    double computedFps = 0.0;
    if (avgSpanMs > 0) {
      computedFps = (1000.0 / avgSpanMs).clamp(0.0, _activeHz);
    }

    final budgetMs = DisplayModeService.frameBudgetMsForHz(_activeHz);
    final jankRate = _totalCount > 0 ? (_jankCount / _totalCount) * 100.0 : 0.0;

    if (mounted) {
      state = FpsMetrics(
        fps: double.parse(computedFps.toStringAsFixed(1)),
        displayHz: _activeHz,
        frameTimeMs: double.parse(avgSpanMs.toStringAsFixed(2)),
        buildTimeMs: double.parse(avgBuildMs.toStringAsFixed(2)),
        rasterTimeMs: double.parse(avgRasterMs.toStringAsFixed(2)),
        budgetMs: double.parse(budgetMs.toStringAsFixed(2)),
        jankPercent: double.parse(jankRate.toStringAsFixed(1)),
        totalFramesSampled: _totalCount,
      );
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

/// Main Riverpod provider for real-time FPS and frame timings.
final fpsMetricsProvider = StateNotifierProvider<FpsMonitorNotifier, FpsMetrics>((ref) {
  final notifier = FpsMonitorNotifier();
  
  // Auto-start listener if overlay is toggled on
  ref.listen<bool>(fpsOverlayVisibleProvider, (previous, next) {
    if (next) {
      notifier.start();
    } else {
      notifier.stop();
    }
  });

  return notifier;
});
