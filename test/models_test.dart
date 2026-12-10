import 'package:doctor_appointment_booking/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UserModel toMap / fromMap round trip', () {
    final user = UserModel(
      id: 'u1',
      name: 'Basel',
      email: 'basel@test.com',
      phoneNumber: '0790000000',
      role: UserRole.doctor,
      createdAt: DateTime(2026, 1, 1),
    );
    final copy = UserModel.fromMap('u1', user.toMap());
    expect(copy.name, 'Basel');
    expect(copy.isDoctor, true);
    expect(copy.isActive, true);
    expect(user.toMap().containsKey('password'), false);
  });

  test('unknown role falls back to patient', () {
    final user = UserModel.fromMap('u2', {'role': 'something'});
    expect(user.role, UserRole.patient);
  });

  test('PatientModel round trip and age', () {
    final patient = PatientModel(
      id: 'p1',
      userId: 'u1',
      dateOfBirth: DateTime(2000, 1, 1),
      gender: 'male',
      city: 'Amman',
    );
    final copy = PatientModel.fromMap('p1', patient.toMap());
    expect(copy.city, 'Amman');
    expect(copy.dateOfBirth, DateTime(2000, 1, 1));
    expect(copy.age, greaterThan(20));
  });

  test('AdminModel round trip', () {
    final admin = AdminModel(
      id: 'a1',
      userId: 'u3',
      lastLogin: DateTime(2026, 12, 1),
    );
    final copy = AdminModel.fromMap('a1', admin.toMap());
    expect(copy.userId, 'u3');
    expect(copy.lastLogin, DateTime(2026, 12, 1));
  });

  test('DoctorModel reads int fee as double', () {
    final doctor = DoctorModel.fromMap('d1', {
      'userId': 'u4',
      'adminId': 'a1',
      'experienceYears': 8,
      'fee': 25,
    });
    expect(doctor.fee, 25.0);
    expect(doctor.experienceYears, 8);
    expect(doctor.adminId, 'a1');
  });

  test('AvailabilityModel time helpers', () {
    const a = AvailabilityModel(
      id: 'av1',
      doctorId: 'd1',
      dayOfWeek: 7,
      startTime: '09:30',
      endTime: '17:00',
    );
    expect(a.dayName, 'Sunday');
    expect(a.startMinutes, 570);
    expect(AvailabilityModel.minutesToTime(570), '09:30');
  });

  test('AppointmentModel round trip and status rules', () {
    final appt = AppointmentModel(
      id: 'ap1',
      patientId: 'p1',
      doctorId: 'd1',
      date: DateTime(2026, 12, 20),
      time: '10:30',
      createdAt: DateTime(2026, 12, 10),
    );
    final copy = AppointmentModel.fromMap('ap1', appt.toMap());
    expect(copy.status, AppointmentStatus.pending);
    expect(copy.dateTime, DateTime(2026, 12, 20, 10, 30));
    expect(copy.canBeChanged, true);

    final cancelled = copy.copyWith(status: AppointmentStatus.cancelled);
    expect(cancelled.blocksSlot, false);
    expect(cancelled.canBeChanged, false);
  });

  test('VisitModel round trip', () {
    final visit = VisitModel(
      id: 'v1',
      appointmentId: 'ap1',
      visitDate: DateTime(2026, 12, 20),
      visitTime: '10:30',
      reason: 'Check-up',
      doctorNotes: 'All good',
    );
    final copy = VisitModel.fromMap('v1', visit.toMap());
    expect(copy.appointmentId, 'ap1');
    expect(copy.doctorNotes, 'All good');
  });
}
