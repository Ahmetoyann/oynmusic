import 'package:flutter/material.dart';

const Color petekGold = Color(0xFFD8A743);

class BrandLogo extends StatelessWidget {
  final double? width;
  final double? height;

  const BrandLogo({
    super.key,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icon/oyn_petek_ana_logo_transparent.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      alignment: Alignment.center,
    );
  }
}
