import 'package:flutter_test/flutter_test.dart';

import 'package:nestfinder/main.dart';

void main() {
  testWidgets('Login page shows and validates', (WidgetTester tester) async {
    await tester.pumpWidget(const NestFinderApp());
    await tester.pumpAndSettle();

    // The login page is the first screen.
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);

    // Tapping Log in with empty fields should show validation errors.
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });
}
