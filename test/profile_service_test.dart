import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/profile_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late ProfileService service;

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = ProfileService(firestore: db);
    for (final (uid, role) in [
      ('p1', UserRole.patient),
      ('d1', UserRole.doctor),
    ]) {
      await db
          .collection('users')
          .doc(uid)
          .set(
            UserModel(
              id: uid,
              name: 'Old Name',
              email: '$uid@mail.com',
              phoneNumber: '+962790000000',
              role: role,
              createdAt: DateTime(2026, 12, 1),
            ).toMap(),
          );
    }
    await db
        .collection('doctors')
        .doc('d1')
        .set(
          const DoctorModel(
            id: 'd1',
            userId: 'd1',
            adminId: 'a1',
            bio: 'Old bio',
            experienceYears: 5,
            fee: 20,
          ).toMap(),
        );
  });

  Matcher throwsCode(String code) =>
      throwsA(isA<ProfileException>().having((e) => e.code, 'code', code));

  group('patient', () {
    test('saves user and patient data together', () async {
      await service.updatePatientProfile(
        'p1',
        name: ' Lina Mansour ',
        phoneNumber: '+962 79 555 0148',
        dateOfBirth: DateTime(1997, 3, 14, 15, 30),
        gender: 'female',
        city: 'Amman',
      );

      final profile = await service.getPatientProfile('p1');
      expect(profile!.user.name, 'Lina Mansour');
      expect(profile.user.phoneNumber, '+962 79 555 0148');
      expect(profile.user.email, 'p1@mail.com');
      expect(profile.patient.dateOfBirth, DateTime(1997, 3, 14));
      expect(profile.patient.gender, 'female');
      expect(profile.patient.city, 'Amman');
    });

    test('only changes the values passed', () async {
      await service.updatePatientProfile('p1', city: 'Irbid');
      await service.updatePatientProfile('p1', gender: 'male');

      final profile = await service.getPatientProfile('p1');
      expect(profile!.user.name, 'Old Name');
      expect(profile.patient.city, 'Irbid');
      expect(profile.patient.gender, 'male');
    });

    test('a patient with no patients document gets an empty one', () async {
      final profile = await service.getPatientProfile('p1');
      expect(profile!.patient.userId, 'p1');
      expect(profile.patient.city, '');
      expect(await service.getPatientProfile('nobody'), isNull);
    });

    test('refuses bad values and saves nothing', () async {
      await expectLater(
        service.updatePatientProfile('p1', name: 'A', city: 'Zarqa'),
        throwsCode('bad-name'),
      );
      await expectLater(
        service.updatePatientProfile('p1', phoneNumber: 'abc'),
        throwsCode('bad-phone'),
      );
      await expectLater(
        service.updatePatientProfile('p1', gender: 'x'),
        throwsCode('bad-gender'),
      );
      await expectLater(
        service.updatePatientProfile(
          'p1',
          dateOfBirth: DateTime.now().add(const Duration(days: 2)),
        ),
        throwsCode('bad-date-of-birth'),
      );

      final profile = await service.getPatientProfile('p1');
      expect(profile!.patient.city, '');
    });
  });

  group('doctor', () {
    test('saves user and doctor data together', () async {
      await service.updateDoctorProfile(
        'd1',
        name: 'Dr. Rania Nasser',
        bio: 'Family doctor. Speaks Arabic and English.',
        experienceYears: 12,
        fee: 25,
      );

      final user = await db.collection('users').doc('d1').get();
      final doctor = await db.collection('doctors').doc('d1').get();
      expect(user.data()!['name'], 'Dr. Rania Nasser');
      expect(
        doctor.data()!['bio'],
        'Family doctor. Speaks Arabic and English.',
      );
      expect(doctor.data()!['experienceYears'], 12);
      expect(doctor.data()!['fee'], 25);
      expect(doctor.data()!['adminId'], 'a1');
    });

    test('refuses a negative fee or bad experience', () async {
      await expectLater(
        service.updateDoctorProfile('d1', fee: -1),
        throwsCode('bad-fee'),
      );
      await expectLater(
        service.updateDoctorProfile('d1', experienceYears: -2),
        throwsCode('bad-experience'),
      );
    });
  });
}
