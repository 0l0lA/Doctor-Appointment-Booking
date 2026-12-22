import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'appointment_service.dart';
import 'availability_service.dart';
import 'doctor_service.dart';

class SlotService {
  final FirebaseFirestore db;
  final DateTime Function() now;
  final int minutes;
  SlotService({
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
    this.minutes = 30,
  }) : db = firestore ?? FirebaseFirestore.instance,
       now = clock ?? DateTime.now {
    if (minutes <= 0) throw ArgumentError.value(minutes);
  }

  List<String> freeTimes(
    DateTime date,
    Iterable<AvailabilityModel> periods,
    Set<String> booked,
  ) {
    final result = <String>{};
    final current = now();
    for (final p in periods) {
      if (!p.isActive || p.dayOfWeek != date.weekday) continue;
      for (int m = p.startMinutes; m + minutes <= p.endMinutes; m += minutes) {
        final time = AvailabilityModel.minutesToTime(m);
        if (!booked.contains(time) &&
            DateTime(date.year, date.month, date.day, 0, m).isAfter(current)) {
          result.add(time);
        }
      }
    }
    return result.toList()..sort();
  }

  Future<List<String>> onDay(String doctor, DateTime date) async {
    final profile = await DoctorService(firestore: db).getDoctor(doctor);
    if (profile == null || !profile.isActive) return [];
    final periods = await AvailabilityService(
      firestore: db,
    ).getPeriodsOn(doctor, date);
    final taken = await AppointmentService(
      firestore: db,
    ).getBookedTimes(doctor, date);
    return freeTimes(date, periods, taken);
  }

  Future<DateTime?> next(String doctor) async {
    final periods = await AvailabilityService(
      firestore: db,
    ).getAvailability(doctor);
    final appointments = AppointmentService(firestore: db);
    final start = now();
    // Every lock can exhaust at most one candidate day. Stop when
    // the first day with an unoccupied time is found.
    if (!periods.any(
      (p) =>
          p.isActive &&
          p.endMinutes - p.startMinutes >= minutes &&
          p.dayOfWeek >= 1 &&
          p.dayOfWeek <= 7,
    )) {
      return null;
    }
    for (int i = 0; ; i++) {
      final date = DateTime(start.year, start.month, start.day + i);
      if (freeTimes(date, periods, {}).isEmpty) continue;
      final times = freeTimes(
        date,
        periods,
        await appointments.getBookedTimes(doctor, date),
      );
      if (times.isNotEmpty) {
        return DateTime(
          date.year,
          date.month,
          date.day,
          0,
          AvailabilityModel.timeToMinutes(times.first),
        );
      }
    }
  }

  Future<List<(ClinicDoctor, DateTime?)>> directory() async {
    final doctors = await DoctorService(firestore: db).getDoctors();
    return Future.wait(doctors.map((d) async => (d, await next(d.id))));
  }
}
