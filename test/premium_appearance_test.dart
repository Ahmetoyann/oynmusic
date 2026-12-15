import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:muzik_app/providers/theme_provider.dart';
import 'package:muzik_app/widgets/premium_name_entry_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saved appearance profile restores its theme and player style',
      () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final provider = ThemeProvider(preferences);

    provider.applyPremiumThemePreset('ocean');
    await provider.setPlayerAppearance('vinyl');
    await provider.saveAppearanceProfile('Night');

    provider.applyPremiumThemePreset('aurora');
    await provider.setPlayerAppearance('glass');
    await provider.applyAppearanceProfile('Night');

    expect(provider.premiumThemePreset, 'ocean');
    expect(provider.primaryColor, const Color(0xFF00B8D9));
    expect(provider.backgroundColor, const Color(0xFF062C3A));
    expect(provider.playerAppearance, 'vinyl');
    expect(preferences.getString('premium_player_appearance'), 'vinyl');
  });

  testWidgets('premium name sheet returns the submitted name without errors',
      (tester) async {
    String? submittedName;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  submittedName = await PremiumNameEntrySheet.show(
                    context: context,
                    title: 'Save appearance',
                    nameLabel: 'Profile name',
                    cancelLabel: 'Cancel',
                    saveLabel: 'Save',
                    accentColor: Colors.deepPurple,
                    icon: Icons.bookmarks_rounded,
                  );
                },
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Night');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(submittedName, 'Night');
    expect(tester.takeException(), isNull);
  });
}
