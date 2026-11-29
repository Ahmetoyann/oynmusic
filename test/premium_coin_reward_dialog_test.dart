import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muzik_app/widgets/premium_coin_reward_dialog.dart';

void main() {
  testWidgets('shows the animated reward amount and can be dismissed',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const PremiumCoinRewardDialog(
                    coins: 50,
                    coinsLabel: 'Coins',
                    title: 'Reward unlocked!',
                    announcement: 'You won 50 Coins!',
                    confirmLabel: 'OK',
                  ),
                ),
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();

    expect(find.text('Reward unlocked!'), findsOneWidget);
    expect(find.text('+50'), findsOneWidget);
    expect(find.text('Coins'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(PremiumCoinRewardDialog), findsNothing);
  });
}
