import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// An error from booking or changing an appointment, with a message that
/// can be shown to the user as it is.
class AppointmentException implements Exception {
  final String code;
  final String message;

  const AppointmentException(this.code, this.message);

  factory AppointmentException.slotTaken() => const AppointmentException(
    'slot-taken',
    'This time was just booked by someone else. Please choose another time.',
  );

  factory AppointmentException.inPast() => const AppointmentException(
    'in-past',
    'This time has already passed. Please choose a later time.',
  );

  factory AppointmentException.notFound() => const AppointmentException(
    'not-found',
    'This appointment was not found.',
  );

  factory AppointmentException.cannotChange() => const AppointmentException(
    'cannot-change',
    'Only pending or confirmed appointments can be changed.',
  );

  @override
  String toString() => 'AppointmentException($code): $message';
}

/// Saves appointments in Firestore and stops two bookings at the same time
/// (task T-013, US-008, US-009).
///
/// Every booked time takes a lock document `slots/{doctorId}_{date}_{time}`
/// in the same transaction as the appointment. A transaction fails if the
/// lock already exists, so two patients who press "Confirm booking" at the
/// same moment cannot both get the time. When an appointment is cancelled
/// or rejected its lock is removed and the time is free again.
///
/// Used by booking (T-011, T-012), my appointments, cancel and reschedule
/// (T-014, T-015), the doctor requests and schedule (T-016, T-018) and the
/// admin bookings (T-022).
class AppointmentService {
  AppointmentService({FirebaseFirestore? firestore, DateTime Function()? now})
    : _db = firestore ?? FirebaseFirestore.instance,
      _now = now ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _db.collection('appointments');
  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('slots');

  /// The id of the lock for one doctor, day and time,
  /// e.g. `d1_2026-12-17_10:30`.
  static String slotId(String doctorId, DateTime date, String time) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${doctorId}_$y-$m-${d}_$time';
  }

  /// Books a time with a doctor. The appointment starts as `pending` until
  /// the doctor accepts it (D-007).
  ///
  /// Throws [AppointmentException.slotTaken] if the time is already booked
  /// and [AppointmentException.inPast] if it has passed.
  Future<AppointmentModel> bookAppointment({
    required String patientId,
    required String doctorId,
    required DateTime date,
    required String time,
    String reason = '',
  }) async {
    final day = DateTime(date.year, date.month, date.day);
    final appointmentRef = _appointments.doc();
    final appointment = AppointmentModel(
      id: appointmentRef.id,
      patientId: patientId,
      doctorId: doctorId,
      date: day,
      time: time,
      reason: reason.trim(),
      createdAt: _now(),
    );
    if (!appointment.dateTime.isAfter(_now())) {
      throw AppointmentException.inPast();
    }

    final slotRef = _slots.doc(slotId(doctorId, day, time));
    await _db.runTransaction((tx) async {
      final slot = await tx.get(slotRef);
      if (slot.exists) throw AppointmentException.slotTaken();
      tx.set(slotRef, _slotData(appointment));
      tx.set(appointmentRef, appointment.toMap());
    });
    return appointment;
  }

  /// One appointment, or null.
  Future<AppointmentModel?> getAppointment(String appointmentId) async {
    final doc = await _appointments.doc(appointmentId).get();
    final data = doc.data();
    if (data == null) return null;
    return AppointmentModel.fromMap(doc.id, data);
  }

  /// The times ("HH:mm") already taken for a doctor on a day. T-012 removes
  /// them from the doctor's working hours to find the free times.
  ///
  /// Reads the slot locks, not the appointments, so a patient can see
  /// which times are taken without seeing other patients' appointments
  /// (the security rules only let a patient read their own).
  Future<Set<String>> getBookedTimes(String doctorId, DateTime date) async {
    final snapshot = await _slots
        .where('doctorId', isEqualTo: doctorId)
        .where('date', isEqualTo: DateTime(date.year, date.month, date.day))
        .get();
    return snapshot.docs.map((d) => d.data()['time'] as String).toSet();
  }

  /// The appointments of a patient, newest first (My appointments, P-008).
  Stream<List<AppointmentModel>> watchPatientAppointments(String patientId) {
    return _appointments
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((s) => _sorted(s.docs, newestFirst: true));
  }

  /// The appointments of a doctor in time order (schedule and requests,
  /// D-005, D-006). Pass [day] for one day only (Today's appointments).
  Stream<List<AppointmentModel>> watchDoctorAppointments(
    String doctorId, {
    DateTime? day,
  }) {
    Query<Map<String, dynamic>> query = _appointments.where(
      'doctorId',
      isEqualTo: doctorId,
    );
    if (day != null) {
      query = query.where(
        'date',
        isEqualTo: DateTime(day.year, day.month, day.day),
      );
    }
    return query.snapshots().map((s) => _sorted(s.docs, newestFirst: false));
  }

  /// Changes the status (accept, reject, complete, cancel). A cancelled or
  /// rejected appointment frees its time again.
  Future<void> updateStatus(
    String appointmentId,
    AppointmentStatus status, {
    String? doctorNotes,
  }) async {
    final ref = _appointments.doc(appointmentId);
    await _db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      final data = doc.data();
      if (data == null) throw AppointmentException.notFound();
      final current = AppointmentModel.fromMap(doc.id, data);
      final allowed = switch (status) {
        AppointmentStatus.confirmed || AppointmentStatus.rejected =>
          current.status == AppointmentStatus.pending,
        AppointmentStatus.cancelled => current.canBeChanged,
        AppointmentStatus.completed =>
          current.status == AppointmentStatus.confirmed &&
              !current.dateTime.isAfter(_now()),
        AppointmentStatus.pending => false,
      };
      if (!allowed) {
        throw const AppointmentException(
          'cannot-change',
          'This action is unavailable for this appointment.',
        );
      }
      final updated = current.copyWith(status: status);

      final slotRef = _slots.doc(
        slotId(current.doctorId, current.date, current.time),
      );
      final slot = await tx.get(slotRef);
      final ownsSlot =
          slot.exists && slot.data()?['appointmentId'] == current.id;

      if (!updated.blocksSlot && ownsSlot) tx.delete(slotRef);
      if (status == AppointmentStatus.completed) {
        final visit = VisitModel(
          id: current.id,
          appointmentId: current.id,
          visitDate: current.date,
          visitTime: current.time,
          reason: current.reason,
          doctorNotes: doctorNotes?.trim() ?? '',
        );
        tx.set(_db.collection('visits').doc(current.id), {
          ...visit.toMap(),
          'patientId': current.patientId,
          'doctorId': current.doctorId,
        });
      }
      tx.update(ref, {'status': status.name});
    });
  }

  /// Cancels a pending or confirmed appointment (P-009, D-010).
  Future<void> cancelAppointment(String appointmentId) =>
      updateStatus(appointmentId, AppointmentStatus.cancelled);

  Future<List<VisitModel>> visits(String patientId) async {
    final result = await _db
        .collection('visits')
        .where('patientId', isEqualTo: patientId)
        .get();
    return result.docs.map((d) => VisitModel.fromMap(d.id, d.data())).toList()
      ..sort((a, b) => b.visitDate.compareTo(a.visitDate));
  }

  /// Moves an appointment to a new day and time (P-010). The old time is
  /// freed, the new time is locked, and the appointment goes back to
  /// `pending` so the doctor accepts the new time.
  Future<AppointmentModel> rescheduleAppointment({
    required String appointmentId,
    required DateTime newDate,
    required String newTime,
  }) async {
    final ref = _appointments.doc(appointmentId);
    final day = DateTime(newDate.year, newDate.month, newDate.day);
    late AppointmentModel updated;

    await _db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      final data = doc.data();
      if (data == null) throw AppointmentException.notFound();
      final current = AppointmentModel.fromMap(doc.id, data);
      if (!current.canBeChanged) throw AppointmentException.cannotChange();

      updated = current.copyWith(
        date: day,
        time: newTime,
        status: AppointmentStatus.pending,
      );
      if (!updated.dateTime.isAfter(_now())) {
        throw AppointmentException.inPast();
      }

      final oldSlotRef = _slots.doc(
        slotId(current.doctorId, current.date, current.time),
      );
      final newSlotRef = _slots.doc(slotId(current.doctorId, day, newTime));
      if (oldSlotRef.id == newSlotRef.id) {
        updated = current;
        return;
      }

      final oldSlot = await tx.get(oldSlotRef);
      final newSlot = await tx.get(newSlotRef);
      if (newSlot.exists) throw AppointmentException.slotTaken();

      if (oldSlot.exists && oldSlot.data()?['appointmentId'] == current.id) {
        tx.delete(oldSlotRef);
      }
      tx.set(newSlotRef, _slotData(updated));
      tx.update(ref, {
        'date': day,
        'time': newTime,
        'status': AppointmentStatus.pending.name,
      });
    });
    return updated;
  }

  Map<String, dynamic> _slotData(AppointmentModel a) => {
    'appointmentId': a.id,
    'doctorId': a.doctorId,
    'date': DateTime(a.date.year, a.date.month, a.date.day),
    'time': a.time,
  };

  List<AppointmentModel> _sorted(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
    required bool newestFirst,
  }) {
    final list = docs
        .map((d) => AppointmentModel.fromMap(d.id, d.data()))
        .toList();
    list.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return newestFirst ? list.reversed.toList() : list;
  }
}
