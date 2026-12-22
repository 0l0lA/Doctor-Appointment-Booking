import 'package:doctor_appointment_booking/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('registration validates before contacting Firebase', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Login()));
    await tester.tap(find.text('Register as a patient'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    for (final (i, value) in ['Lina', 'abcd', 'bad', '123', 'abcd'].indexed) {
      await tester.enterText(fields.at(i), value);
    }
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pump();
    for (final message in [
      'Enter a valid email',
      'Enter 7 to 15 digits',
      'Use at least 6 characters',
      'Passwords do not match',
    ]) {
      expect(find.text(message), findsOneWidget);
    }
  });
}
