import 'package:doctor_appointment_booking/thaer_ui/main.dart';
import 'package:doctor_appointment_booking/thaer_ui/design.dart';
import 'package:doctor_appointment_booking/thaer_ui/screens.dart';
import 'package:doctor_appointment_booking/models/models.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Welcome, sign in and invalid password reset email', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: clinicTheme(), home: const Welcome()),
    );
    await tester.ensureVisible(find.text('Skip').first);
    await tester.tap(find.text('Skip').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'bad');
    await tester.ensureVisible(find.text('Send reset link'));
    await tester.tap(find.text('Send reset link'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    await tester.ensureVisible(find.text('Back to sign in'));
    await tester.tap(find.text('Back to sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });
  for (final role in UserRole.values) {
    for (final width in [360.0, 402.0, 1100.0]) {
      testWidgets('${role.name} navigation at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, width == 402 ? 874 : 760);
        addTearDown(tester.view.reset);
        final db = FakeFirebaseFirestore();
        final user = UserModel.fromMap('me', {
          'role': role.name,
          'name': 'Tala',
        });
        await db.collection('users').doc('d').set({
          'name': 'Sam',
          'role': 'doctor',
          'status': 'active',
        });
        await db.collection('doctors').doc('d').set({
          'userId': 'd',
          'bio': 'Family medicine',
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: clinicTheme(),
            home: Clinic(user: user, firestore: db),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(role == UserRole.admin ? 'Overview' : 'Tala'),
          findsOneWidget,
        );
        expect(
          find.byType(width < 760 ? NavigationBar : NavigationRail),
          findsOneWidget,
        );
        Future<void> tap(String label) async {
          await tester.tap(find.text(label).first);
          await tester.pumpAndSettle();
        }

        if (user.isPatient) {
          expect(find.text('Requests'), findsNothing);
          await tap('Doctors');
          await tap('View profile');
          expect(find.textContaining('Family medicine'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.event_note));
          await tester.pumpAndSettle();
          expect(find.text('No records yet'), findsOneWidget);
        } else if (user.isDoctor) {
          expect(find.text('Patients'), findsNothing);
          await tap('Hours');
          await tap('Add working hours');
          await tap('Monday');
          await tester.tap(
            find.widgetWithText(FilledButton, 'Save Monday hours'),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(
            (await db.collection('availability').get())
                .docs
                .single['dayOfWeek'],
            1,
          );
          expect(find.textContaining('09:00'), findsOneWidget);
          await tester.tap(find.byIcon(Icons.inbox_outlined));
          await tester.pumpAndSettle();
          expect(find.text('No records yet'), findsOneWidget);
        } else {
          expect(find.text('Active doctors'), findsOneWidget);
          expect(find.text('1'), findsWidgets);
          await tap('Doctors');
          expect(find.text('Sam'), findsOneWidget);
          await tap('Add doctor');
          expect(find.byType(TextFormField), findsNWidgets(6));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('A patient books, reviews, moves and cancels a visit', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await db.collection('users').doc('d').set({
      'role': 'doctor',
      'name': 'Rania',
      'status': 'active',
    });
    await db.collection('doctors').doc('d').set({'userId': 'd'});
    await db
        .collection('availability')
        .doc('period')
        .set(
          AvailabilityModel(
            id: 'period',
            doctorId: 'd',
            dayOfWeek: tomorrow.weekday,
            startTime: '09:00',
            endTime: '10:00',
          ).toMap(),
        );
    await tester.pumpWidget(
      MaterialApp(
        theme: clinicTheme(),
        home: Clinic(
          user: UserModel.fromMap('p', {'role': 'patient', 'name': 'Lina'}),
          firestore: db,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> press(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await press(find.text('Doctors').first);
    await press(find.text('Book'));
    await press(find.text('Continue'));
    await press(find.text('09:00'));
    await tester.enterText(find.byType(TextFormField), 'Follow-up');
    await press(find.byType(FilledButton));
    expect((await db.collection('slots').get()).docs, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
    expect(find.textContaining('09:30'), findsOneWidget);
    expect(find.text('Request sent · pending'), findsOneWidget);
    await press(find.text('View appointments'));
    await press(find.text('Details'));
    expect(find.textContaining('Reason: Follow-up'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await press(find.text('Reschedule'));
    await press(find.text('Continue'));
    await press(find.text('09:30'));
    await press(find.byType(FilledButton));
    expect(find.textContaining('09:30'), findsOneWidget);
    expect((await db.collection('slots').get()).docs, hasLength(1));
    await press(find.text('Cancel'));
    await press(find.byType(FilledButton));
    expect(find.text('Cancelled'), findsOneWidget);
    expect((await db.collection('slots').get()).docs, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    await press(find.byIcon(Icons.groups_outlined));
    expect(find.textContaining('09:00'), findsOneWidget);
  });
}
