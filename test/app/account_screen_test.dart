import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plantcare/features/settings/account_screen.dart';
import 'package:plantcare/state/cloud.dart';
import 'package:plantcare/ui/theme.dart';

class _ConfiguredAccount implements CloudAccount {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('sign-in buttons have space between them at large text sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cloudAccountProvider.overrideWith((_) => _ConfiguredAccount()),
          cloudUserProvider.overrideWith((_) => Stream<User?>.value(null)),
        ],
        child: MaterialApp(
          theme: plantTheme(Brightness.light),
          home: const AccountScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Rect button(String label) => tester.getRect(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(OutlinedButton),
      ),
    );

    final google = button('Continue with Google');
    final email = button('Continue with email');
    expect(email.top - google.bottom, greaterThanOrEqualTo(8));
    expect(google.width, email.width);
    expect(tester.takeException(), isNull);
  });
}
