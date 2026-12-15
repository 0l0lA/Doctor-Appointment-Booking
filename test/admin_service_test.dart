import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/admin_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AdminService service;
  final now = DateTime(2026, 12, 15, 12);

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = AdminService(firestore: db, now: () => now);

    Future<void> user(
      String id,
      UserRole role,
      DateTime created, {
      UserStatus status = UserStatus.active,
    }) => db
        .collection('users')
        .doc(id)
        .set(
          UserModel(
            id: id,
            name: id,
            email: '$id@mail.com',
            phoneNumber: '',
            role: role,
            status: status,
            createdAt: created,
          ).toMap(),
        );

    await user('p1', UserRole.patient, DateTime(2026, 12, 1));
    await user('p2', UserRole.patient, DateTime(2026, 12, 10));
    await user(
      'p3',
      UserRole.patient,
      DateTime(2026, 12, 5),
      status: UserStatus.disabled,
    );
    await user('d1', UserRole.doctor, DateTime(2026, 11, 1));
    await user(
      'd2',
      UserRole.doctor,
      DateTime(2026, 11, 2),
      status: UserStatus.disabled,
    );
    await user('a1', UserRole.admin, DateTime(2026, 10, 1));

    Future<void> appt(
      String id,
      DateTime date,
      AppointmentStatus status,
      DateTime created,
    ) => db
        .collection('appointments')
        .doc(id)
        .set(
          AppointmentModel(
            id: id,
            patientId: 'p1',
            doctorId: 'd1',
            date: date,
            time: '10:00',
            status: status,
            createdAt: created,
          ).toMap(),
        );

    final today = DateTime(2026, 12, 15);
    await appt(
      'x1',
      today,
      AppointmentStatus.confirmed,
      DateTime(2026, 12, 14),
    );
    await appt('x2', today, AppointmentStatus.pending, DateTime(2026, 12, 15));
    await appt(
      'x3',
      DateTime(2026, 12, 16),
      AppointmentStatus.cancelled,
      DateTime(2026, 12, 15),
    );
    await appt(
      'x4',
      DateTime(2026, 12, 2),
      AppointmentStatus.completed,
      DateTime(2026, 11, 30),
    );
    await appt(
      'x5',
      DateTime(2026, 12, 17),
      AppointmentStatus.rejected,
      DateTime(2026, 12, 9),
    );
  });

  test('getDashboardStats counts users and appointments', () async {
    final stats = await service.getDashboardStats();

    expect(stats.patients, 3);
    expect(stats.doctors, 2);
    expect(stats.activeDoctors, 1);
    expect(stats.admins, 1);
    expect(stats.disabledUsers, 2);

    expect(stats.appointments, 5);
    expect(stats.appointmentsToday, 2);
    expect(stats.pending, 1);
    expect(stats.confirmed, 1);
    expect(stats.completed, 1);
    expect(stats.cancelled, 2);
    expect(stats.cancellationRate, closeTo(0.4, 1e-9));
  });

  test('lastSevenDays counts bookings by the day they were made', () async {
    final stats = await service.getDashboardStats();

    expect(stats.lastSevenDays.keys.first, DateTime(2026, 12, 9));
    expect(stats.lastSevenDays.keys.last, DateTime(2026, 12, 15));
    expect(stats.lastSevenDays[DateTime(2026, 12, 15)], 2);
    expect(stats.lastSevenDays[DateTime(2026, 12, 14)], 1);
    expect(stats.lastSevenDays[DateTime(2026, 12, 9)], 1);
    expect(stats.lastSevenDays.values.reduce((a, b) => a + b), 4);
  });

  test('watchUsers lists users newest first, by role', () async {
    final all = await service.watchUsers().first;
    expect(all.first.id, 'p2');
    expect(all, hasLength(6));

    final patients = await service.watchUsers(role: UserRole.patient).first;
    expect(patients.map((u) => u.id), ['p2', 'p3', 'p1']);
  });

  test('watchAllAppointments lists newest first, by status', () async {
    final all = await service.watchAllAppointments().first;
    expect(all.first.id, 'x5');
    expect(all.last.id, 'x4');

    final pending = await service
        .watchAllAppointments(status: AppointmentStatus.pending)
        .first;
    expect(pending.map((a) => a.id), ['x2']);
  });

  test('empty clinic', () async {
    final empty = AdminService(firestore: FakeFirebaseFirestore());
    final stats = await empty.getDashboardStats();
    expect(stats.appointments, 0);
    expect(stats.cancellationRate, 0);
  });
}
