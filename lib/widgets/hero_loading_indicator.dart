import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:muzik_app/widgets/brand_logo.dart';

class HeroLoadingIndicator extends StatefulWidget {
  final String? message;
  final double size;

  const HeroLoadingIndicator({
    super.key,
    this.message,
    this.size = 40.0,
  });

  @override
  State<HeroLoadingIndicator> createState() => _HeroLoadingIndicatorState();
}

class _HeroLoadingIndicatorState extends State<HeroLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;
    final indicatorSize = widget.size + 28;

    return Container(
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Transform.rotate(
                    angle: _controller.value * 2 * math.pi,
                    child: child,
                  );
                },
                child: SizedBox(
                  width: indicatorSize,
                  height: indicatorSize,
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: (indicatorSize - 16) / 2,
                        child: _hexagon(),
                      ),
                      Positioned(
                        top: indicatorSize * 0.2,
                        right: 0,
                        child: _hexagon(),
                      ),
                      Positioned(
                        bottom: indicatorSize * 0.2,
                        right: 0,
                        child: _hexagon(),
                      ),
                      Positioned(
                        bottom: 0,
                        left: (indicatorSize - 16) / 2,
                        child: _hexagon(),
                      ),
                      Positioned(
                        bottom: indicatorSize * 0.2,
                        left: 0,
                        child: _hexagon(),
                      ),
                      Positioned(
                        top: indicatorSize * 0.2,
                        left: 0,
                        child: _hexagon(),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: petekGold.withValues(alpha: 0.22),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: BrandLogo(
                  width: widget.size,
                  height: widget.size,
                ),
              ),
            ],
          ),
          if (widget.message != null) ...[
            const SizedBox(height: 24),
            Text(
              widget.message!,
              style: TextStyle(
                  color: primaryColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 4,
                    )
                  ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hexagon() {
    return Icon(
      Icons.hexagon_outlined,
      size: 16,
      color: petekGold.withValues(alpha: 0.85),
    );
  }
}
