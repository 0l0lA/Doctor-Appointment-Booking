import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// An error in the working hours the doctor entered, with a message the
/// Days & hours screen can show.
class AvailabilityException implements Exception {
  final String code;
  final String message;

  const AvailabilityException(this.code, this.message);

  @override
  String toString() => 'AvailabilityException($code): $message';
}

/// Saves the doctor working days and hours in Firestore (task T-017,
/// US-017, US-018, report D-004, figure 33 "Days & hours").
///
/// Each working period is one document in `availability` (Stage 1
/// mapping: AV_ID, D_ID, Day_Of_Week, Start_Time, End_Time, Is_Active).
/// A day can have more than one period, for example Sunday 09:00-12:00
/// and 13:00-17:00 with a lunch break.
class AvailabilityService {
  AvailabilityService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _availability =>
      _db.collection('availability');

  static final _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  /// All periods of a doctor, sorted by day (Monday first) then start time.
  Future<List<AvailabilityModel>> getAvailability(String doctorId) async {
    final snapshot = await _availability
        .where('doctorId', isEqualTo: doctorId)
        .get();
    return _sorted(snapshot.docs);
  }

  /// Same as [getAvailability], and emits again when the doctor saves.
  Stream<List<AvailabilityModel>> watchAvailability(String doctorId) {
    return _availability
        .where('doctorId', isEqualTo: doctorId)
        .snapshots()
        .map((s) => _sorted(s.docs));
  }

  /// The active periods of a doctor on one date. T-012 builds the free
  /// time slots from these.
  Future<List<AvailabilityModel>> getPeriodsOn(
    String doctorId,
    DateTime date,
  ) async {
    final all = await getAvailability(doctorId);
    return all.where((p) => p.isActive && p.dayOfWeek == date.weekday).toList();
  }

  /// Replaces all working periods of a doctor with [periods] ("Save
  /// schedule" on figure 33).
  ///
  /// Throws [AvailabilityException] if a time is not "HH:mm", a period
  /// ends before it starts, or two active periods on the same day overlap.
  Future<void> saveWeek(
    String doctorId,
    List<AvailabilityModel> periods,
  ) async {
    validate(periods);

    final existing = await _availability
        .where('doctorId', isEqualTo: doctorId)
        .get();
    final batch = _db.batch();
    for (final doc in existing.docs) {
      batch.delete(doc.reference);
    }
    for (final p in periods) {
      final ref = p.id.isEmpty ? _availability.doc() : _availability.doc(p.id);
      batch.set(ref, {...p.toMap(), 'doctorId': doctorId});
    }
    await batch.commit();
  }

  /// Checks the periods before saving. Public so the screen can check
  /// while the doctor is typing.
  static void validate(List<AvailabilityModel> periods) {
    for (final p in periods) {
      if (p.dayOfWeek < 1 || p.dayOfWeek > 7) {
        throw const AvailabilityException(
          'bad-day',
          'Please choose a day of the week.',
        );
      }
      if (!_timePattern.hasMatch(p.startTime) ||
          !_timePattern.hasMatch(p.endTime)) {
        throw const AvailabilityException(
          'bad-time',
          'Please enter times as HH:mm, for example 09:00.',
        );
      }
      if (p.endMinutes <= p.startMinutes) {
        throw AvailabilityException(
          'end-before-start',
          'On ${p.dayName} the end time must be after the start time.',
        );
      }
    }

    for (var day = 1; day <= 7; day++) {
      final sameDay =
          periods.where((p) => p.isActive && p.dayOfWeek == day).toList()
            ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      for (var i = 1; i < sameDay.length; i++) {
        if (sameDay[i].startMinutes < sameDay[i - 1].endMinutes) {
          throw AvailabilityException(
            'overlap',
            'On ${sameDay[i].dayName} two time ranges overlap.',
          );
        }
      }
    }
  }

  List<AvailabilityModel> _sorted(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final list = docs
        .map((d) => AvailabilityModel.fromMap(d.id, d.data()))
        .toList();
    list.sort((a, b) {
      final byDay = a.dayOfWeek.compareTo(b.dayOfWeek);
      return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
    });
    return list;
  }
}
