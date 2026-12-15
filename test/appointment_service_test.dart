import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/appointment_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppointmentService service;
  final now = DateTime(2026, 12, 15, 9, 0);
  final tomorrow = DateTime(2026, 12, 16);

  setUp(() {
    db = FakeFirebaseFirestore();
    service = AppointmentService(firestore: db, now: () => now);
  });

  Future<AppointmentModel> book(
    String patient, {
    String doctor = 'd1',
    DateTime? date,
    String time = '10:30',
  }) => service.bookAppointment(
    patientId: patient,
    doctorId: doctor,
    date: date ?? tomorrow,
    time: time,
    reason: 'Check-up',
  );

  Matcher throwsCode(String code) =>
      throwsA(isA<AppointmentException>().having((e) => e.code, 'code', code));

  group('bookAppointment', () {
    test('saves a pending appointment and locks the time', () async {
      final a = await book('p1');

      expect(a.status, AppointmentStatus.pending);
      final saved = await service.getAppointment(a.id);
      expect(saved!.patientId, 'p1');
      expect(saved.time, '10:30');
      expect(saved.reason, 'Check-up');

      final slot = await db
          .collection('slots')
          .doc(AppointmentService.slotId('d1', tomorrow, '10:30'))
          .get();
      expect(slot.data()!['appointmentId'], a.id);
    });

    test('stops a second booking of the same time', () async {
      await book('p1');

      await expectLater(book('p2'), throwsCode('slot-taken'));
      final all = await db.collection('appointments').get();
      expect(all.docs, hasLength(1));
    });

    test('allows the same time with another doctor or another time', () async {
      await book('p1');
      await book('p2', doctor: 'd2');
      await book('p3', time: '11:00');

      final all = await db.collection('appointments').get();
      expect(all.docs, hasLength(3));
    });

    test('refuses a time that has passed', () async {
      await expectLater(
        book('p1', date: DateTime(2026, 12, 15), time: '08:00'),
        throwsCode('in-past'),
      );
    });
  });

  group('status changes', () {
    test('cancel frees the time so it can be booked again', () async {
      final a = await book('p1');

      await service.cancelAppointment(a.id);

      expect(
        (await service.getAppointment(a.id))!.status,
        AppointmentStatus.cancelled,
      );
      expect(await service.getBookedTimes('d1', tomorrow), isEmpty);
      await book('p2');
    });

    test('reject frees the time, accept keeps it', () async {
      final a = await book('p1');
      final b = await book('p2', time: '11:00');

      await service.updateStatus(a.id, AppointmentStatus.confirmed);
      await service.updateStatus(b.id, AppointmentStatus.rejected);

      expect(await service.getBookedTimes('d1', tomorrow), {'10:30'});
      await expectLater(book('p3'), throwsCode('slot-taken'));
      await book('p3', time: '11:00');
    });

    test('a cancelled appointment cannot be cancelled again', () async {
      final a = await book('p1');
      await service.cancelAppointment(a.id);

      await expectLater(
        service.cancelAppointment(a.id),
        throwsCode('cannot-change'),
      );
    });

    test('unknown appointment', () async {
      await expectLater(
        service.updateStatus('nope', AppointmentStatus.confirmed),
        throwsCode('not-found'),
      );
    });
  });

  group('rescheduleAppointment', () {
    test('moves the lock and sets the status back to pending', () async {
      final a = await book('p1');
      await service.updateStatus(a.id, AppointmentStatus.confirmed);

      final moved = await service.rescheduleAppointment(
        appointmentId: a.id,
        newDate: tomorrow,
        newTime: '12:00',
      );

      expect(moved.time, '12:00');
      expect(moved.status, AppointmentStatus.pending);
      expect(await service.getBookedTimes('d1', tomorrow), {'12:00'});
      await book('p2'); // 10:30 is free again
    });

    test('refuses a time that is taken', () async {
      final a = await book('p1');
      await book('p2', time: '12:00');

      await expectLater(
        service.rescheduleAppointment(
          appointmentId: a.id,
          newDate: tomorrow,
          newTime: '12:00',
        ),
        throwsCode('slot-taken'),
      );
      expect((await service.getAppointment(a.id))!.time, '10:30');
    });
  });

  group('lists', () {
    test('patient list newest first, doctor day list in time order', () async {
      await book('p1', time: '09:30');
      await book('p1', date: DateTime(2026, 12, 18), time: '10:00');
      await book('p2', time: '08:30');

      final patient = await service.watchPatientAppointments('p1').first;
      expect(patient.map((a) => a.date.day), [18, 16]);

      final day = await service
          .watchDoctorAppointments('d1', day: tomorrow)
          .first;
      expect(day.map((a) => a.time), ['08:30', '09:30']);
    });
  });
}
