import 'package:flutter/material.dart';

class PremiumBadge extends StatelessWidget {
  const PremiumBadge({
    super.key,
    this.width = 88,
    this.height = 28,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icon/Ornate Golden Premium Logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Premium',
    );
  }
}
