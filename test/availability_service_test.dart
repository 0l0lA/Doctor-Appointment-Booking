import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/availability_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AvailabilityService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = AvailabilityService(firestore: db);
  });

  AvailabilityModel period(
    int day,
    String start,
    String end, {
    bool active = true,
  }) => AvailabilityModel(
    id: '',
    doctorId: 'd1',
    dayOfWeek: day,
    startTime: start,
    endTime: end,
    isActive: active,
  );

  Matcher throwsCode(String code) =>
      throwsA(isA<AvailabilityException>().having((e) => e.code, 'code', code));

  test('saveWeek saves periods and getAvailability sorts them', () async {
    await service.saveWeek('d1', [
      period(DateTime.sunday, '13:00', '17:00'),
      period(DateTime.sunday, '09:00', '12:00'),
      period(DateTime.monday, '09:00', '14:00'),
    ]);

    final list = await service.getAvailability('d1');
    expect(list.map((p) => '${p.dayOfWeek} ${p.startTime}'), [
      '1 09:00',
      '7 09:00',
      '7 13:00',
    ]);
    expect(list.every((p) => p.doctorId == 'd1'), isTrue);
  });

  test('saveWeek replaces the old week', () async {
    await service.saveWeek('d1', [period(1, '09:00', '17:00')]);
    await service.saveWeek('d1', [period(2, '10:00', '12:00')]);

    final list = await service.getAvailability('d1');
    expect(list, hasLength(1));
    expect(list.single.dayOfWeek, 2);
  });

  test('saveWeek does not touch other doctors', () async {
    await db
        .collection('availability')
        .add(
          AvailabilityModel(
            id: '',
            doctorId: 'd2',
            dayOfWeek: 1,
            startTime: '09:00',
            endTime: '12:00',
          ).toMap(),
        );

    await service.saveWeek('d1', [period(1, '09:00', '17:00')]);

    expect(await service.getAvailability('d2'), hasLength(1));
  });

  test('getPeriodsOn returns active periods of that weekday', () async {
    await service.saveWeek('d1', [
      period(DateTime.wednesday, '09:00', '12:00'),
      period(DateTime.wednesday, '13:00', '15:00', active: false),
      period(DateTime.thursday, '09:00', '12:00'),
    ]);

    // 16 Dec 2026 is a Wednesday.
    final periods = await service.getPeriodsOn('d1', DateTime(2026, 12, 16));
    expect(periods.map((p) => p.startTime), ['09:00']);
  });

  group('validate', () {
    test('end before start', () {
      expect(
        () => AvailabilityService.validate([period(1, '12:00', '09:00')]),
        throwsCode('end-before-start'),
      );
    });

    test('bad time format', () {
      expect(
        () => AvailabilityService.validate([period(1, '9:00', '12:00')]),
        throwsCode('bad-time'),
      );
      expect(
        () => AvailabilityService.validate([period(1, '09:00', '25:00')]),
        throwsCode('bad-time'),
      );
    });

    test('overlapping ranges on the same day', () {
      expect(
        () => AvailabilityService.validate([
          period(1, '09:00', '12:00'),
          period(1, '11:00', '14:00'),
        ]),
        throwsCode('overlap'),
      );
    });

    test('touching ranges and inactive overlaps are fine', () {
      AvailabilityService.validate([
        period(1, '09:00', '12:00'),
        period(1, '12:00', '14:00'),
        period(1, '10:00', '11:00', active: false),
      ]);
    });

    test('bad day', () {
      expect(
        () => AvailabilityService.validate([period(0, '09:00', '12:00')]),
        throwsCode('bad-day'),
      );
    });
  });

  test('saveWeek saves nothing when the week is not valid', () async {
    await service.saveWeek('d1', [period(1, '09:00', '17:00')]);

    await expectLater(
      service.saveWeek('d1', [period(1, '12:00', '09:00')]),
      throwsCode('end-before-start'),
    );
    expect((await service.getAvailability('d1')).single.endTime, '17:00');
  });
}
