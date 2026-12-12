import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/assets/app_assets.dart';

/// Adds animated, independently rendered jungle artwork around a roulette.
/// The child diameter remains fixed while decorative layers may overflow it.
class RouletteJungleDecoration extends StatefulWidget {
  const RouletteJungleDecoration({
    required this.diameter,
    required this.child,
    super.key,
  });

  final double diameter;
  final Widget child;

  @override
  State<RouletteJungleDecoration> createState() =>
      _RouletteJungleDecorationState();
}

class _RouletteJungleDecorationState extends State<RouletteJungleDecoration>
    with TickerProviderStateMixin {
  late final List<AnimationController> _foliage;
  late final AnimationController _toucan;
  late final AnimationController _jaguar;
  bool _animationsStarted = false;

  @override
  void initState() {
    super.initState();
    _foliage = [
      3600,
      4300,
      5100,
      3900,
      4700,
    ].map((ms) => _controller(Duration(milliseconds: ms))).toList();
    _toucan = _controller(const Duration(milliseconds: 4100));
    _jaguar = _controller(const Duration(milliseconds: 5000));
  }

  AnimationController _controller(Duration duration) =>
      AnimationController(vsync: this, duration: duration);

  List<AnimationController> get _controllers => [..._foliage, _toucan, _jaguar];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion && _animationsStarted) {
      for (final controller in _controllers) {
        controller.stop();
        controller.value = 0;
      }
      _animationsStarted = false;
    } else if (!reduceMotion && !_animationsStarted) {
      for (final controller in _controllers) {
        controller.repeat();
      }
      _animationsStarted = true;
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _image(String asset) => RepaintBoundary(
    child: Image.asset(
      asset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
    ),
  );

  Widget _sway({
    required AnimationController controller,
    required Widget child,
    required double phase,
    required double rotation,
    required double horizontalShift,
    required double verticalShift,
    required Alignment pivot,
    double breathing = 0,
  }) => AnimatedBuilder(
    animation: controller,
    child: child,
    builder: (context, child) {
      final cycle = controller.value * math.pi * 2 + phase;
      final sway = math.sin(cycle);
      return Transform.translate(
        offset: Offset(horizontalShift * sway, verticalShift * math.cos(cycle)),
        child: Transform.rotate(
          alignment: pivot,
          angle: rotation * sway,
          child: Transform.scale(
            scale: 1 + breathing * (0.5 + 0.5 * math.sin(cycle)),
            child: child,
          ),
        ),
      );
    },
  );

  Widget _positionedImage({
    required String asset,
    required double centerX,
    required double centerY,
    required double width,
    required double height,
    required AnimationController controller,
    required double phase,
    required double rotation,
    required double horizontalShift,
    required double verticalShift,
    required Alignment pivot,
    String? debugKey,
    bool flip = false,
    bool protectDisc = false,
    double breathing = 0,
  }) {
    final d = widget.diameter;
    final left = d * (0.5 + centerX - width / 2);
    final top = d * (0.5 + centerY - height / 2);
    Widget image = _sway(
      controller: controller,
      phase: phase,
      rotation: rotation,
      horizontalShift: d * horizontalShift,
      verticalShift: d * verticalShift,
      pivot: pivot,
      breathing: breathing,
      child: flip
          ? Transform.flip(flipX: true, child: _image(asset))
          : _image(asset),
    );
    if (protectDisc) {
      image = ClipPath(
        clipBehavior: Clip.antiAlias,
        clipper: _DiscSafeFoliageClipper(
          diameter: d,
          imageLeft: left,
          imageTop: top,
        ),
        child: image,
      );
    }

    return Positioned(
      left: left,
      top: top,
      width: d * width,
      height: d * height,
      child: IgnorePointer(
        key: debugKey == null ? null : ValueKey(debugKey),
        child: ExcludeSemantics(child: image),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.diameter;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Rear foliage, animals, and bottom vines sit behind the wheel.
        _positionedImage(
          asset: AppAssets.rouletteFoliageBackLeft,
          centerX: -0.303,
          centerY: -0.398,
          width: 0.42,
          height: 0.34,
          controller: _foliage[0],
          phase: 0.2,
          rotation: 0.035,
          horizontalShift: 0.004,
          verticalShift: 0.006,
          pivot: const Alignment(0.8, 0.8),
          debugKey: 'foliage-back-left',
        ),
        _positionedImage(
          asset: AppAssets.rouletteFoliageBackRight,
          centerX: 0.316,
          centerY: -0.373,
          width: 0.46,
          height: 0.38,
          controller: _foliage[1],
          phase: 1.3,
          rotation: 0.04,
          horizontalShift: 0.004,
          verticalShift: 0.006,
          pivot: const Alignment(-0.8, 0.8),
          debugKey: 'foliage-back-right',
        ),
        _positionedImage(
          asset: AppAssets.rouletteFoliageBottom,
          centerX: 0.025,
          centerY: 0.455,
          width: 0.90,
          height: 0.29,
          controller: _foliage[2],
          phase: 0.8,
          rotation: 0.025,
          horizontalShift: 0.003,
          verticalShift: 0.005,
          pivot: const Alignment(0.8, -0.8),
          debugKey: 'foliage-bottom',
        ),
        _positionedImage(
          asset: AppAssets.rouletteToucan,
          centerX: -0.495,
          centerY: -0.056,
          width: 0.45,
          height: 0.33,
          controller: _toucan,
          phase: 0.7,
          rotation: 0.025,
          horizontalShift: 0.001,
          verticalShift: 0.006,
          pivot: const Alignment(0.55, 0.75),
          debugKey: 'jungle-toucan',
        ),
        _positionedImage(
          asset: AppAssets.rouletteJaguar,
          centerX: 0.51,
          centerY: -0.119,
          width: 0.58,
          height: 0.58,
          controller: _jaguar,
          phase: 2,
          rotation: 0.01,
          horizontalShift: 0.001,
          verticalShift: 0.003,
          pivot: const Alignment(-0.8, 0.8),
          breathing: 0.004,
          debugKey: 'jungle-jaguar',
        ),
        Center(
          child: SizedBox.square(dimension: d, child: widget.child),
        ),
        // Foreground foliage overlaps the outer rim. The even-odd clip keeps
        // leaf pixels off the central playing surface and player avatars.
        _positionedImage(
          asset: AppAssets.rouletteFoliageFrontLeft,
          centerX: -0.467,
          centerY: 0.09,
          width: 0.58,
          height: 0.672,
          controller: _foliage[3],
          phase: 2.7,
          rotation: 0.04,
          horizontalShift: 0.004,
          verticalShift: 0.006,
          pivot: const Alignment(0.8, -0.8),
          debugKey: 'foliage-front-left',
          protectDisc: true,
        ),
        _positionedImage(
          asset: AppAssets.rouletteFoliageFrontRight,
          centerX: 0.525,
          centerY: 0.123,
          width: 0.40,
          height: 0.672,
          controller: _foliage[4],
          phase: 3.3,
          rotation: 0.035,
          horizontalShift: 0.004,
          verticalShift: 0.006,
          pivot: const Alignment(-0.8, 0.8),
          debugKey: 'foliage-front-right',
          protectDisc: true,
        ),
      ],
    );
  }
}

class _DiscSafeFoliageClipper extends CustomClipper<Path> {
  const _DiscSafeFoliageClipper({
    required this.diameter,
    required this.imageLeft,
    required this.imageTop,
  });

  final double diameter;
  final double imageLeft;
  final double imageTop;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addOval(
      Rect.fromCircle(
        center: Offset(diameter / 2 - imageLeft, diameter / 2 - imageTop),
        radius: diameter * 0.38,
      ),
    );

  @override
  bool shouldReclip(_DiscSafeFoliageClipper oldClipper) =>
      diameter != oldClipper.diameter ||
      imageLeft != oldClipper.imageLeft ||
      imageTop != oldClipper.imageTop;
}
