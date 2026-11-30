import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

// ─── Channel ─────────────────────────────────────────────────────────────────

/// MethodChannel that talks to the Kotlin PlayInlineInstallHelper.
/// This must match the channel name registered in MainActivity.kt.
const _kChannel = MethodChannel('velvet/play_inline_install');

// ─── State ───────────────────────────────────────────────────────────────────

enum PlayInstallStatus {
  idle,
  checking,
  available,   // Update ready — show inline prompt
  pending,     // User dismissed half-sheet, install is pending
  downloading,
  installing,
  upToDate,
  unavailable, // Not on Play Store / sideloaded
  error,
}

class PlayInstallState {
  final PlayInstallStatus status;
  final String? errorMessage;
  final int downloadProgress; // 0-100

  const PlayInstallState({
    this.status = PlayInstallStatus.idle,
    this.errorMessage,
    this.downloadProgress = 0,
  });

  bool get hasUpdate => status == PlayInstallStatus.available ||
      status == PlayInstallStatus.pending;
  bool get isWorking => status == PlayInstallStatus.downloading ||
      status == PlayInstallStatus.installing ||
      status == PlayInstallStatus.checking;

  PlayInstallState copyWith({
    PlayInstallStatus? status,
    String? errorMessage,
    int? downloadProgress,
  }) =>
      PlayInstallState(
        status: status ?? this.status,
        errorMessage: errorMessage ?? this.errorMessage,
        downloadProgress: downloadProgress ?? this.downloadProgress,
      );
}

// ─── Service ─────────────────────────────────────────────────────────────────

/// Manages Google Play In-App Updates (immediate + flexible) via a
/// MethodChannel backed by the Play Core library on the Kotlin side.
///
/// Flow:
///  1. Call [checkForUpdate] — platform checks Play for an available update.
///  2. If [PlayInstallStatus.available], call [startFlexibleUpdate] to trigger
///     the half-sheet UI that Google Play shows on top of your activity.
///  3. Listen to [stateStream] for download/install progress.
///  4. When install completes, call [completeFlexibleUpdate] to restart.
class PlayInlineInstallService extends StateNotifier<PlayInstallState> {
  final _log = Logger();
  final _controller = StreamController<PlayInstallState>.broadcast();

  PlayInlineInstallService() : super(const PlayInstallState()) {
    // Listen for progress events pushed from Kotlin.
    _kChannel.setMethodCallHandler(_onMethodCall);
  }

  Stream<PlayInstallState> get stateStream => _controller.stream;

  // ── Platform callbacks ────────────────────────────────────────────────────

  Future<void> _onMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onUpdateDownloading':
        final progress = (call.arguments as num?)?.toInt() ?? 0;
        _emit(state.copyWith(
          status: PlayInstallStatus.downloading,
          downloadProgress: progress,
        ));
      case 'onUpdateDownloaded':
        _emit(state.copyWith(status: PlayInstallStatus.pending));
      case 'onUpdateInstalling':
        _emit(state.copyWith(status: PlayInstallStatus.installing));
      case 'onUpdateFailed':
        _emit(state.copyWith(
          status: PlayInstallStatus.error,
          errorMessage: call.arguments as String? ?? 'Update failed.',
        ));
    }
  }

  void _emit(PlayInstallState next) {
    state = next;
    _controller.add(next);
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// Check Play Store for an available update.
  /// Sets status to [PlayInstallStatus.available] or [PlayInstallStatus.upToDate].
  Future<void> checkForUpdate() async {
    _emit(state.copyWith(status: PlayInstallStatus.checking, errorMessage: null));
    try {
      final result = await _kChannel
          .invokeMethod<String>('checkForUpdate')
          .timeout(const Duration(seconds: 15));
      switch (result) {
        case 'available':
          _emit(state.copyWith(status: PlayInstallStatus.available));
        case 'unavailable':
          _emit(state.copyWith(status: PlayInstallStatus.unavailable));
        case 'upToDate':
        default:
          _emit(state.copyWith(status: PlayInstallStatus.upToDate));
      }
    } on PlatformException catch (e) {
      // Not on Play Store (sideloaded / debug) or Play Core not present.
      _log.d('[PlayInstall] Not available: ${e.code} — ${e.message}');
      _emit(state.copyWith(status: PlayInstallStatus.unavailable));
    } on TimeoutException {
      _emit(state.copyWith(
        status: PlayInstallStatus.error,
        errorMessage: 'Update check timed out.',
      ));
    } catch (e) {
      _log.e('[PlayInstall] checkForUpdate error: $e');
      _emit(state.copyWith(status: PlayInstallStatus.unavailable));
    }
  }

  /// Launch the Google Play flexible-update half-sheet.
  /// The half-sheet is shown by Play Store on top of your Activity —
  /// no custom UI required.
  Future<void> startFlexibleUpdate() async {
    try {
      await _kChannel.invokeMethod<void>('startFlexibleUpdate');
      _emit(state.copyWith(status: PlayInstallStatus.downloading, downloadProgress: 0));
    } on PlatformException catch (e) {
      _emit(state.copyWith(
        status: PlayInstallStatus.error,
        errorMessage: e.message ?? 'Could not start update.',
      ));
    }
  }

  /// Call this when install is [PlayInstallStatus.pending] to trigger the
  /// app restart and apply the downloaded update.
  Future<void> completeFlexibleUpdate() async {
    try {
      await _kChannel.invokeMethod<void>('completeUpdate');
    } on PlatformException catch (e) {
      _emit(state.copyWith(
        status: PlayInstallStatus.error,
        errorMessage: e.message ?? 'Could not complete update.',
      ));
    }
  }

  /// Trigger an immediate (full-screen) update for critical releases.
  Future<void> startImmediateUpdate() async {
    try {
      await _kChannel.invokeMethod<void>('startImmediateUpdate');
    } on PlatformException catch (e) {
      _emit(state.copyWith(
        status: PlayInstallStatus.error,
        errorMessage: e.message ?? 'Could not start immediate update.',
      ));
    }
  }

  void reset() {
    _emit(const PlayInstallState());
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final playInlineInstallProvider =
    StateNotifierProvider<PlayInlineInstallService, PlayInstallState>((ref) {
  return PlayInlineInstallService();
});

// ─── Update banner widget ──────────────────────────────────────────────────

/// A subtle animated banner to show when an update has been downloaded
/// and is waiting to be applied. Placed at the bottom of any scaffold.
class PlayUpdateReadyBanner extends ConsumerWidget {
  const PlayUpdateReadyBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playInlineInstallProvider);

    if (state.status != PlayInstallStatus.pending) return const SizedBox.shrink();

    return SafeArea(
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 280),
        offset: state.status == PlayInstallStatus.pending
            ? Offset.zero
            : const Offset(0, 1),
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1DB954), Color(0xFF17A84A)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1DB954).withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                HapticFeedback.mediumImpact();
                ref
                    .read(playInlineInstallProvider.notifier)
                    .completeFlexibleUpdate();
              },
              child: const Padding(
                padding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.system_update_rounded,
                        color: Colors.white, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Update ready to install',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Tap to restart and apply',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded,
                        color: Colors.white70, size: 14),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
