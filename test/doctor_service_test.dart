import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/doctor_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late DoctorService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = DoctorService(firestore: db);
  });

  Future<void> addDoctor(
    String uid,
    String name, {
    UserStatus status = UserStatus.active,
    double fee = 25,
  }) async {
    await db
        .collection('users')
        .doc(uid)
        .set(
          UserModel(
            id: uid,
            name: name,
            email: '$uid@medibook.app',
            phoneNumber: '+962790000000',
            role: UserRole.doctor,
            status: status,
            createdAt: DateTime(2026, 12, 1),
          ).toMap(),
        );
    await db
        .collection('doctors')
        .doc(uid)
        .set(
          DoctorModel(
            id: uid,
            userId: uid,
            adminId: 'a1',
            bio: 'Family doctor',
            experienceYears: 12,
            fee: fee,
          ).toMap(),
        );
  }

  test('getDoctors joins doctors with users and sorts by name', () async {
    await addDoctor('d2', 'Dr. Sara Haddad');
    await addDoctor('d1', 'Dr. Rania Nasser', fee: 30);

    final doctors = await service.getDoctors();

    expect(doctors.map((d) => d.name), ['Dr. Rania Nasser', 'Dr. Sara Haddad']);
    expect(doctors.first.fee, 30);
    expect(doctors.first.experienceYears, 12);
    expect(doctors.first.email, 'd1@medibook.app');
  });

  test('getDoctors hides deactivated doctors unless asked', () async {
    await addDoctor('d1', 'Dr. Rania Nasser');
    await addDoctor('d2', 'Dr. Khaled Shami', status: UserStatus.disabled);

    expect((await service.getDoctors()).map((d) => d.id), ['d1']);
    expect(await service.getDoctors(activeOnly: false), hasLength(2));
  });

  test('getDoctors skips a doctor with no users document', () async {
    await db.collection('doctors').doc('x').set({'userId': 'missing'});
    await addDoctor('d1', 'Dr. Rania Nasser');

    expect((await service.getDoctors()).map((d) => d.id), ['d1']);
  });

  test('getDoctor returns one doctor or null', () async {
    await addDoctor('d1', 'Dr. Rania Nasser');

    expect((await service.getDoctor('d1'))?.name, 'Dr. Rania Nasser');
    expect(await service.getDoctor('nope'), isNull);
  });

  test('saveDoctor creates and then updates the doctor', () async {
    await addDoctor('d1', 'Dr. Rania Nasser');
    final doctor = (await service.getDoctor('d1'))!.doctor;

    await service.saveDoctor(doctor.copyWith(fee: 40, bio: 'Paediatrics'));

    final saved = await service.getDoctor('d1');
    expect(saved!.fee, 40);
    expect(saved.bio, 'Paediatrics');
    expect(saved.doctor.adminId, 'a1');
  });

  test('watchDoctors emits again when a doctor is added', () async {
    await addDoctor('d1', 'Dr. Rania Nasser');

    final stream = service.watchDoctors();
    expect(stream.map((list) => list.length), emitsInOrder([1, 2]));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await addDoctor('d2', 'Dr. Sara Haddad');
  });

  test('initials skip the Dr. title', () {
    ClinicDoctor withName(String name) => ClinicDoctor(
      doctor: const DoctorModel(id: 'd', userId: 'd', adminId: 'a'),
      user: UserModel(
        id: 'd',
        name: name,
        email: '',
        phoneNumber: '',
        role: UserRole.doctor,
        createdAt: DateTime(2026),
      ),
    );

    expect(withName('Dr. Rania Nasser').initials, 'RN');
    expect(withName('Omar').initials, 'O');
    expect(withName('').initials, '?');
  });
}
