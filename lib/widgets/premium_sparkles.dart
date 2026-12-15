import 'package:flutter/material.dart';

class PremiumSparkles extends StatelessWidget {
  const PremiumSparkles({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFFF1B8),
          Color(0xFFFFC83D),
          Color(0xFFB87908),
        ],
      ).createShader(bounds),
      child: Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: size,
      ),
    );
  }
}
