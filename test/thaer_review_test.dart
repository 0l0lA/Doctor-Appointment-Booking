import 'dart:async';

import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/account_service.dart';
import 'package:doctor_appointment_booking/services/appointment_service.dart';
import 'package:doctor_appointment_booking/thaer_ui/design.dart';
import 'package:doctor_appointment_booking/thaer_ui/main.dart';
import 'package:doctor_appointment_booking/thaer_ui/screens.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> press(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester tester, String label) =>
    press(tester, find.text(label).first);

Future<void> fill(WidgetTester tester, List<String> values) async {
  final fields = find.byType(TextFormField);
  expect(fields, findsNWidgets(values.length));
  for (final (i, value) in values.indexed) {
    await tester.enterText(fields.at(i), value);
  }
  await tester.pumpAndSettle();
}

// Intercept this one action. The production method creates a second Firebase app.
class RecordingAccounts extends AccountService {
  RecordingAccounts(FakeFirebaseFirestore db) : super(firestore: db);
  (String, String, String, String, String)? request;
  @override
  Future<void> addDoctor({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String bio,
    required String adminId,
  }) async {
    request = (name, email, phone, bio, adminId);
  }
}

Future<void> openClinic(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  String id, {
  AccountService? accounts,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  for (final (key, role, name) in [
    ('p', 'patient', 'Lina'),
    ('d', 'doctor', 'Dr. Rania'),
    ('a', 'admin', 'Omar'),
  ]) {
    await db.collection('users').doc(key).set({
      'name': name,
      'role': role,
      'status': 'active',
      'email': '$key@example.test',
      'phoneNumber': '0000000000',
      'createdAt': DateTime.now(),
    });
  }
  await db.collection('doctors').doc('d').set({
    'userId': 'd',
    'bio': 'Family medicine',
  });
  final person = await db.collection('users').doc(id).get();
  await tester.pumpWidget(
    MaterialApp(
      theme: clinicTheme(),
      home: Clinic(
        user: UserModel.fromMap(id, person.data()!),
        firestore: db,
        accountService: accounts,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> seedAppointment(
  FakeFirebaseFirestore db, {
  bool past = false,
}) async {
  final now = DateTime.now();
  final date = DateTime(now.year, now.month, now.day + (past ? -1 : 1));
  await db
      .collection('appointments')
      .doc('booking')
      .set(
        AppointmentModel(
          id: 'booking',
          patientId: 'p',
          doctorId: 'd',
          date: date,
          time: '09:00',
          reason: 'Follow-up',
          createdAt: now,
          status: past
              ? AppointmentStatus.confirmed
              : AppointmentStatus.pending,
        ).toMap(),
      );
}

void main() {
  testWidgets('#20 theme is shared by the brand, forms and cards', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: clinicTheme(), home: const Login()),
    );
    final theme = Theme.of(tester.element(find.byType(Form)));
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Poppins');
    expect(theme.textTheme.bodyMedium!.fontFamilyFallback, contains('Cairo'));
    expect(theme.inputDecorationTheme.filled, isTrue);
    expect(theme.cardTheme.color, Colors.white);
    final palette = theme.colorScheme;
    for (final (ink, background) in [
      (palette.onPrimary, palette.primary),
      (palette.primary, Colors.white),
      (palette.primary, theme.scaffoldBackgroundColor),
      (palette.onSurface, palette.primaryContainer),
    ]) {
      final luminance = [ink.computeLuminance(), background.computeLuminance()]
        ..sort();
      expect(
        (luminance.last + .05) / (luminance.first + .05),
        greaterThanOrEqualTo(4.5),
      );
    }
    final mark = tester.widget<CalendarMark>(find.byType(CalendarMark));
    expect(mark.light, isFalse);
    expect(theme.colorScheme.primary, const Color(0xff2563eb));
    expect(theme.filledButtonTheme.style!.minimumSize!.resolve({})!.height, 54);
  });

  testWidgets(
    '#23 Show the splash during setup and recover after a failed start',
    (t) async {
      final first = Completer<Widget>();
      int attempts = 0;
      await t.pumpWidget(
        Startup(
          initialize: () {
            if (++attempts == 1) return first.future;
            return Future.value(
              MaterialApp(theme: clinicTheme(), home: const Welcome()),
            );
          },
        ),
      );
      expect(find.byType(Loading), findsOneWidget);
      first.completeError(StateError('offline'));
      await t.pumpAndSettle();
      await click(t, 'Try again');
      expect(attempts, 2);
      expect(find.text('Next'), findsOneWidget);
    },
  );

  testWidgets('#23 Register a patient, sign out and request a reset link', (
    t,
  ) async {
    final db = FakeFirebaseFirestore();
    final auth = MockFirebaseAuth();
    await t.pumpWidget(BookingApp(auth: auth, firestore: db));
    await t.pumpAndSettle();
    await click(t, 'Skip');
    await click(t, 'Sign up');
    await fill(t, [
      'Lina',
      'p@example.test',
      '0000000000',
      'demoPass',
      'different',
    ]);
    await press(t, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(auth.currentUser, isNull);
    await t.enterText(find.byType(TextFormField).last, 'demoPass');
    await press(t, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.text('Lina'), findsOneWidget);
    expect(find.text('Requests'), findsNothing);
    await press(t, find.byTooltip('Sign out'));
    await click(t, 'Skip');
    await click(t, 'Forgot password?');
    await fill(t, ['p@example.test']);
    await click(t, 'Send reset link');
    expect(find.text('Check your inbox for a reset link.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets(
    '#22 Changing a role or disabling a session clears private routes',
    (t) async {
      final db = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'm', email: 'm@example.test'),
      );
      final profile = db.collection('users').doc('m');
      await profile.set({'role': 'admin', 'name': 'Omar', 'status': 'active'});
      await t.pumpWidget(BookingApp(auth: auth, firestore: db));
      await t.pumpAndSettle();
      await click(t, 'Skip');
      await fill(t, ['m@example.test', 'demoPass']);
      await click(t, 'Sign in');
      await click(t, 'Doctors');
      await click(t, 'Add doctor');
      expect(find.byType(AlertDialog), findsOneWidget);
      await profile.update({'role': 'doctor'});
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Requests'), findsWidgets);
      expect(find.text('Patients'), findsNothing);
      await click(t, 'Hours');
      await click(t, 'Add working hours');
      await profile.update({'status': 'disabled'});
      await t.pumpAndSettle();
      expect(find.text('Choose weekday'), findsNothing);
      expect(find.text('Account unavailable'), findsOneWidget);
      await click(t, 'Sign out');
      expect(find.text('Next'), findsOneWidget);
    },
  );

  testWidgets(
    '#26 Filter on name and bio, clear empty searches and hide unavailable booking',
    (t) async {
      final db = FakeFirebaseFirestore();
      await openClinic(t, db, 'p');
      await click(t, 'Doctors');
      Future<void> search(String query) async {
        await t.enterText(find.byType(TextField), query);
        await t.pumpAndSettle();
      }

      await search('  rANia  ');
      expect(find.text('Dr. Rania'), findsOneWidget);
      await search('family');
      expect(find.text('No working hours'), findsOneWidget);
      await search('unknown');
      expect(find.text('No matching doctors'), findsOneWidget);
      await press(t, find.byTooltip('Clear search'));
      await click(t, 'View profile');
      expect(find.textContaining('Family medicine'), findsOneWidget);
      expect(find.text('Book appointment'), findsNothing);
    },
  );

  testWidgets(
    '#34 Inspect the patient and visit history, accept and filter the schedule',
    (t) async {
      final db = FakeFirebaseFirestore();
      await seedAppointment(db);
      await db.collection('visits').doc('old').set({
        'patientId': 'p',
        'appointmentId': 'old',
        'visitDate': DateTime.now().subtract(const Duration(days: 4)),
        'visitTime': '10:00',
        'reason': 'Check-up',
        'doctorNotes': 'Review next week',
      });
      await openClinic(t, db, 'd');
      await click(t, 'Requests');
      await click(t, 'Patient info');
      expect(find.textContaining('p@example.test'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await click(t, 'Past visits');
      expect(find.textContaining('Review next week'), findsOneWidget);
      await click(t, 'Close');
      await click(t, 'Accept');
      expect(find.text('No records yet'), findsOneWidget);
      await press(t, find.byIcon(Icons.date_range));
      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
      await click(t, 'Today only');
      expect(find.text('No records yet'), findsOneWidget);
      await click(t, 'Today only');
      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
    },
  );

  testWidgets(
    '#34 Reject a request and complete a past confirmed visit with notes',
    (t) async {
      final db = FakeFirebaseFirestore();
      await seedAppointment(db);
      await openClinic(t, db, 'd');
      await click(t, 'Requests');
      await click(t, 'Reject');
      await press(t, find.byIcon(Icons.date_range));
      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('Rejected'), findsOneWidget);
      await seedAppointment(db, past: true);
      await t.pumpAndSettle();
      await click(t, 'Complete visit');
      await fill(t, ['Return next month']);
      await press(t, find.widgetWithText(FilledButton, 'Save visit'));
      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      await click(t, 'Past visits');
      expect(find.textContaining('Return next month'), findsOneWidget);
    },
  );

  testWidgets('#38 View totals, manage a patient and review a booking', (
    t,
  ) async {
    final db = FakeFirebaseFirestore();
    await seedAppointment(db);
    await openClinic(t, db, 'a');
    await click(t, 'Statistics');
    expect(find.text('Bookings created in the last 7 days'), findsOneWidget);
    expect(find.textContaining('Disabled accounts: 0'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await click(t, 'Patients');
    await click(t, 'Deactivate');
    expect(find.text('Disabled'), findsOneWidget);
    await click(t, 'Activate');
    expect(find.text('Active'), findsOneWidget);
    await press(t, find.byIcon(Icons.event_note));
    await click(t, 'Details');
    expect(find.textContaining('Patient: Lina'), findsOneWidget);
    expect(find.textContaining('Doctor: Dr. Rania'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await click(t, 'Cancel');
    await click(t, 'Back');
    expect(find.text('Dr. Rania'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    await click(t, 'Cancel');
    await click(t, 'Confirm cancellation');
    expect(find.text('Dr. Rania'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
  });

  testWidgets(
    '#38 Add form passes the right fields and edit updates the list',
    (t) async {
      final db = FakeFirebaseFirestore();
      final accounts = RecordingAccounts(db);
      await openClinic(t, db, 'a', accounts: accounts);
      await click(t, 'Doctors');
      await click(t, 'Add doctor');
      await fill(t, [
        'Sara',
        '0000000000',
        'Family medicine',
        's@example.test',
        'demoPass',
        'demoPass',
      ]);
      await press(t, find.widgetWithText(FilledButton, 'Add doctor'));
      expect(accounts.request, (
        'Sara',
        's@example.test',
        '0000000000',
        'Family medicine',
        'a',
      ));
      expect(find.byType(AlertDialog), findsNothing);
      await click(t, 'Edit');
      await fill(t, ['Rania M.', '0000000000', 'General practice']);
      await press(t, find.widgetWithText(FilledButton, 'Edit doctor'));
      expect(find.text('Rania M.'), findsOneWidget);
      await click(t, 'Remove');
      await click(t, 'Back');
      expect(find.text('Rania M.'), findsOneWidget);
    },
  );

  testWidgets('#29 A competing booking shows an error instead of a receipt', (
    t,
  ) async {
    final db = FakeFirebaseFirestore();
    await openClinic(t, db, 'p');
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    await db
        .collection('availability')
        .doc('period')
        .set(
          AvailabilityModel(
            id: 'period',
            doctorId: 'd',
            dayOfWeek: tomorrow.weekday,
            startTime: '09:00',
            endTime: '09:30',
          ).toMap(),
        );
    await click(t, 'Doctors');
    await click(t, 'Book');
    await click(t, 'Continue');
    await click(t, '09:00');
    await AppointmentService(firestore: db).bookAppointment(
      patientId: 'another',
      doctorId: 'd',
      date: tomorrow,
      time: '09:00',
    );
    await click(t, 'Confirm booking');
    expect(find.textContaining('booked by someone else'), findsOneWidget);
    expect(find.text('Request sent · pending'), findsNothing);
    expect((await db.collection('appointments').get()).docs, hasLength(1));
    await click(t, 'Back');
    await click(t, 'Book');
    await click(t, 'Continue');
    expect(find.text('No free times'), findsOneWidget);
    await click(t, 'Back');
  });

  testWidgets('#34 Correct invalid hours, edit a shift and remove it', (
    t,
  ) async {
    final db = FakeFirebaseFirestore();
    await openClinic(t, db, 'd');
    await click(t, 'Hours');
    await click(t, 'Add working hours');
    await press(t, find.widgetWithText(SimpleDialogOption, 'Monday'));
    await fill(t, ['12:30', '12:00']);
    final save = find.widgetWithText(FilledButton, 'Save Monday hours');
    await press(t, save);
    expect(find.textContaining('end time must be after'), findsOneWidget);
    await fill(t, ['11:30', '12:00']);
    await press(t, save);
    expect(find.textContaining('11:30'), findsOneWidget);
    await click(t, 'Edit');
    await press(t, find.widgetWithText(SimpleDialogOption, 'Monday'));
    final id = (await db.collection('availability').get()).docs.single.id;
    await fill(t, ['10:00', '12:00']);
    await press(t, save);
    expect(find.text('Saved Monday · 10:00 – 12:00'), findsOneWidget);
    expect(find.text('10:00 – 12:00'), findsOneWidget);
    final saved = await db.collection('availability').doc(id).get();
    expect(saved['startTime'], '10:00');
    expect(saved['endTime'], '12:00');
    await press(t, find.byIcon(Icons.home_outlined));
    await click(t, 'Hours');
    expect(find.text('10:00 – 12:00'), findsOneWidget);
    await click(t, 'Remove');
    await press(t, find.byType(FilledButton));
    expect(find.text('No records yet'), findsOneWidget);
  });
}
