import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import 'package:lottie/lottie.dart';

Future<LottieComposition?> _dotLottieDecoder(List<int> bytes) {
  return LottieComposition.decodeZip(
    bytes,
    filePicker: (files) {
      return files.firstWhereOrNull(
        (f) => f.name.startsWith('animations/') && f.name.endsWith('.json'),
      );
    },
  );
}

/// Lightweight wrapper for bundled Lottie animations.
/// Animations live in `assets/animations/`:
///   • success.json         — circle + check stroke reveal
///   • medal_badge.json     — gold star badge with shine sweep
///   • done.json            — ring draw + tick reveal (loops well)
///   • loading.json         — spinning arc (always looping)
///   • 5stars.lottie        — 5-star celebration burst
///   • Hello.lottie         — greeting / welcome wave
///   • voiceideavault.lottie— voice/mic pulse for idea vault
///   • moneyforasking.lottie— achievement / money celebration
class AppLottie extends StatelessWidget {
  const AppLottie({
    super.key,
    required this.asset,
    this.size = 120,
    this.repeat = false,
    this.animate = true,
    this.fit = BoxFit.contain,
    this.filterQuality = FilterQuality.medium,
    this.isLottieFormat = false,
  });

  final String asset;
  final double size;
  final bool repeat;
  final bool animate;
  final BoxFit fit;
  final FilterQuality filterQuality;
  /// Set true when the asset uses the binary .lottie format.
  final bool isLottieFormat;

  // Named factory convenience constructors ─────────────────────────────────
  static Widget success({Key? key, double size = 120, bool repeat = false}) =>
      AppLottie(key: key, asset: 'success', size: size, repeat: repeat);

  static Widget medalBadge({Key? key, double size = 120, bool repeat = false}) =>
      AppLottie(key: key, asset: 'medal_badge', size: size, repeat: repeat);

  static Widget done({Key? key, double size = 120, bool repeat = false}) =>
      AppLottie(key: key, asset: 'done', size: size, repeat: repeat);

  static Widget loading({Key? key, double size = 48}) =>
      AppLottie(key: key, asset: 'loading', size: size, repeat: true);

  // .lottie binary format convenience constructors ──────────────────────────
  static Widget fiveStars({Key? key, double size = 120, bool repeat = false}) =>
      AppLottie(key: key, asset: '5stars', size: size, repeat: repeat, isLottieFormat: true);

  static Widget hello({Key? key, double size = 120, bool repeat = false}) =>
      AppLottie(key: key, asset: 'Hello', size: size, repeat: repeat, isLottieFormat: true);

  static Widget voiceIdeaVault({Key? key, double size = 64, bool repeat = true}) =>
      AppLottie(key: key, asset: 'voiceideavault', size: size, repeat: repeat, isLottieFormat: true);

  static Widget moneyAchievement({Key? key, double size = 120, bool repeat = false}) =>
      AppLottie(key: key, asset: 'moneyforasking', size: size, repeat: repeat, isLottieFormat: true);

  String get _path => isLottieFormat
      ? 'assets/animations/$asset.lottie'
      : 'assets/animations/$asset.json';

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Lottie.asset(
        _path,
        decoder: isLottieFormat ? _dotLottieDecoder : null,
        fit: fit,
        animate: animate,
        repeat: repeat,
        filterQuality: filterQuality,
        // Cap at 30fps to reduce GPU load on mid-range devices.
        frameRate: const FrameRate(30),
        options: LottieOptions(enableMergePaths: true),
      ),
    );
  }
}

/// Plays a Lottie animation exactly once and then holds the final frame.
/// Calls [onComplete] when the animation finishes.
/// Set [isLottieFormat] to true for binary `.lottie` files.
class AppLottieOnce extends StatefulWidget {
  const AppLottieOnce({
    super.key,
    required this.asset,
    this.size = 120,
    this.onComplete,
    this.isLottieFormat = false,
  });

  final String asset;
  final double size;
  final VoidCallback? onComplete;
  final bool isLottieFormat;

  @override
  State<AppLottieOnce> createState() => _AppLottieOnceState();
}

class _AppLottieOnceState extends State<AppLottieOnce>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this);
    _ctrl.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onComplete?.call();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: Lottie.asset(
        widget.isLottieFormat
            ? 'assets/animations/${widget.asset}.lottie'
            : 'assets/animations/${widget.asset}.json',
        decoder: widget.isLottieFormat ? _dotLottieDecoder : null,
        controller: _ctrl,
        frameRate: const FrameRate(30),
        options: LottieOptions(enableMergePaths: true),
        onLoaded: (comp) {
          _ctrl.duration = comp.duration;
          _ctrl.forward();
        },
      ),
    );
  }
}
