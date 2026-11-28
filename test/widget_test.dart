import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:muzik_app/pages/splash_screen.dart';

void main() {
  testWidgets('splash screen displays app branding',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen()),
    );
    expect(find.text('OYN Music'), findsOneWidget);
  });
}
