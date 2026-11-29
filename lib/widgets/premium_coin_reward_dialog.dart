import 'dart:math' as math;

import 'package:flutter/material.dart';

class PremiumCoinRewardDialog extends StatefulWidget {
  const PremiumCoinRewardDialog({
    required this.coins,
    required this.coinsLabel,
    required this.title,
    required this.announcement,
    required this.confirmLabel,
    super.key,
  });

  final int coins;
  final String coinsLabel;
  final String title;
  final String announcement;
  final String confirmLabel;

  @override
  State<PremiumCoinRewardDialog> createState() =>
      _PremiumCoinRewardDialogState();
}

class _PremiumCoinRewardDialogState extends State<PremiumCoinRewardDialog>
    with SingleTickerProviderStateMixin {
  static const _gold = Color(0xFFFFC857);

  late final AnimationController _controller;
  late final Animation<double> _coinScale;
  late final Animation<double> _coinCount;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _coinScale = Tween<double>(begin: 0.25, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _coinCount = Tween<double>(begin: 0, end: widget.coins.toDouble()).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.24, 0.82, curve: Curves.easeOutCubic),
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF30230D), Color(0xFF17130B), Color(0xFF100F0D)],
            ),
            borderRadius: BorderRadius.circular(28),
            border:
                Border.all(color: _gold.withValues(alpha: 0.65), width: 1.4),
            boxShadow: [
              BoxShadow(
                color: _gold.withValues(alpha: 0.22),
                blurRadius: 36,
                spreadRadius: 2,
              ),
              const BoxShadow(
                color: Colors.black54,
                blurRadius: 24,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => CustomPaint(
                      painter: _RewardBurstPainter(
                        progress: _controller.value,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _gold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: _gold.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _gold,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.35,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 142,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: 15,
                              right: 44,
                              child: Icon(
                                Icons.star_rounded,
                                color: _gold.withValues(alpha: 0.8),
                                size: 18,
                              ),
                            ),
                            Positioned(
                              bottom: 20,
                              left: 48,
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                color: _gold.withValues(alpha: 0.75),
                                size: 16,
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _controller,
                              builder: (context, child) => Transform.rotate(
                                angle:
                                    math.sin(_controller.value * math.pi) * 0.1,
                                child: Transform.scale(
                                  scale: _coinScale.value,
                                  child: child,
                                ),
                              ),
                              child: Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFFFFF0A6),
                                      Color(0xFFFFC857),
                                      Color(0xFFDA8414),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFFFE9A0),
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _gold.withValues(alpha: 0.45),
                                      blurRadius: 28,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.paid_rounded,
                                  color: Color(0xFF704008),
                                  size: 66,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Semantics(
                        liveRegion: true,
                        label: widget.announcement,
                        excludeSemantics: true,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, child) => Text(
                            '+${_coinCount.value.round()}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: _gold,
                              fontSize: 54,
                              height: 1.05,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.5,
                              shadows: [
                                Shadow(
                                    color: Color(0x66FFC857), blurRadius: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.coinsLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: const Color(0xFF241704),
                            elevation: 6,
                            shadowColor: _gold.withValues(alpha: 0.35),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            widget.confirmLabel,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RewardBurstPainter extends CustomPainter {
  const _RewardBurstPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1 - progress).clamp(0.0, 1.0).toDouble();
    if (fade == 0) return;

    final center = Offset(size.width / 2, size.height * 0.34);
    final paint = Paint()
      ..color = _PremiumCoinRewardDialogState._gold.withValues(
        alpha: fade * 0.85,
      );

    for (var index = 0; index < 24; index++) {
      final angle = index * math.pi * 2 / 24;
      final distance = 24 + progress * 74;
      final point = center +
          Offset(math.cos(angle) * distance, math.sin(angle) * distance);
      final radius = index.isEven ? 2.6 : 1.7;
      canvas.drawCircle(point, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RewardBurstPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
