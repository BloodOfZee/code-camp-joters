import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_dm/main.dart';
import 'package:prism_dm/models/download_models.dart';
import 'package:prism_dm/services/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('PrismDM renders all 5 Liquid Glass screens in Light and Dark mode',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController();
    await controller.initialize();

    await tester.pumpWidget(PrismDmApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 300));

    // Downloads tab
    expect(find.text('PrismDM'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);

    // Switch to Browser tab
    await tester.tap(find.text('Browser'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Prism Shield — High Strength'), findsOneWidget);

    // Switch to Torrents tab
    await tester.tap(find.text('Torrents'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Torrents & Magnets'), findsOneWidget);

    // Switch to Files tab
    await tester.tap(find.text('Files'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Smart Vault & Files'), findsOneWidget);

    // Switch to Settings tab and toggle Light / Dark Liquid Glass
    await tester.tap(find.text('Settings'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Settings & Cloud Sync'), findsOneWidget);

    controller.setThemePreference(AppThemePreference.light);
    await tester.pump(const Duration(milliseconds: 250));
    expect(controller.themeMode, ThemeMode.light);

    controller.setThemePreference(AppThemePreference.dark);
    await tester.pump(const Duration(milliseconds: 250));
    expect(controller.themeMode, ThemeMode.dark);

    controller.dispose();
  });
}
