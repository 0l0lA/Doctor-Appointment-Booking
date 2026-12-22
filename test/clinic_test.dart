import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/account_service.dart';
import 'package:doctor_appointment_booking/services/appointment_service.dart';
import 'package:doctor_appointment_booking/services/slot_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late DateTime now;
  late AppointmentService appointments;
  setUp(() {
    db = FakeFirebaseFirestore();
    now = DateTime(2026, 12, 21, 9);
    appointments = AppointmentService(firestore: db, now: () => now);
  });
  Future<AppointmentModel> book() => appointments.bookAppointment(
    patientId: 'p',
    doctorId: 'd',
    date: now,
    time: '09:30',
    reason: 'Check-up',
  );
  test('excludes past, locked and partial slots and finds next week', () async {
    final service = SlotService(firestore: db, clock: () => now);
    const period = AvailabilityModel(
      id: 'a',
      doctorId: 'd',
      dayOfWeek: 1,
      startTime: '09:00',
      endTime: '10:15',
    );
    await db.collection('availability').doc('a').set(period.toMap());
    await db.collection('users').doc('d').set({
      'role': 'doctor',
      'status': 'active',
    });
    await db.collection('doctors').doc('d').set({'userId': 'd'});
    expect(await service.onDay('d', now), ['09:30']);
    final a = await book();
    expect(await service.next('d'), DateTime(2026, 12, 28, 9));
    await appointments.cancelAppointment(a.id);
    expect(await service.next('d'), DateTime(2026, 12, 21, 9, 30));
    await AccountService(firestore: db).removeDoctor('d');
    expect(await service.onDay('d', now), isEmpty);
  });
  test('completion saves one visit and prevents later changes', () async {
    final a = await book();
    await appointments.updateStatus(a.id, AppointmentStatus.confirmed);
    now = now.add(const Duration(hours: 1));
    await appointments.updateStatus(
      a.id,
      AppointmentStatus.completed,
      doctorNotes: ' Follow up ',
    );
    await expectLater(
      appointments.cancelAppointment(a.id),
      throwsA(isA<AppointmentException>()),
    );
    expect((await appointments.visits('p')).single.doctorNotes, 'Follow up');
    expect(
      (await appointments.getAppointment(a.id))!.status,
      AppointmentStatus.completed,
    );
  });
  test('removed doctor stays disabled', () async {
    final accounts = AccountService(firestore: db);
    final user = db.collection('users').doc('d');
    final doctor = db.collection('doctors').doc('d');
    await user.set({'role': 'doctor', 'status': 'disabled'});
    await doctor.set({'userId': 'd'});
    await accounts.setActive('d', true);
    expect((await user.get()).data()!['status'], 'active');
    await accounts.editDoctor('d', name: 'Sam', phone: '12345678', bio: 'GP');
    expect((await doctor.get()).data()!['bio'], 'GP');
    await accounts.removeDoctor('d');
    expect((await doctor.get()).exists, false);
    expect((await user.get()).data()!['status'], 'disabled');
    await expectLater(accounts.setActive('d', true), throwsStateError);
  });
}
