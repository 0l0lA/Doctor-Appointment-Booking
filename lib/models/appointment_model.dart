import 'model_utils.dart';

/// The life cycle of an appointment (report P-008, P-011, D-007, D-008,
/// D-010).
///
/// pending   -> the patient booked, waiting for the doctor
/// confirmed -> the doctor accepted
/// rejected  -> the doctor refused
/// cancelled -> the patient or the doctor cancelled
/// completed -> the visit happened
enum AppointmentStatus { pending, confirmed, rejected, cancelled, completed }

/// A booking between a patient and a doctor (table `Appointments` in the
/// Stage 1 mapping, Firestore collection: `appointments`).
///
/// AP_ID PK, P_ID FK -> Patients, D_ID FK -> Doctors, Date, Time, Reason,
/// Status, Created_At.
class AppointmentModel {
  final String id;
  final String patientId;
  final String doctorId;

  /// The day of the appointment (time part ignored).
  final DateTime date;

  /// "HH:mm", 24-hour, e.g. "10:30".
  final String time;

  final String reason;
  final AppointmentStatus status;
  final DateTime createdAt;

  const AppointmentModel({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.date,
    required this.time,
    this.reason = '',
    this.status = AppointmentStatus.pending,
    required this.createdAt,
  });

  /// The exact date and time the appointment starts.
  DateTime get dateTime {
    final parts = time.split(':');
    return DateTime(
      date.year,
      date.month,
      date.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
  }

  /// Shown under "upcoming" in My appointments (P-008).
  bool get isUpcoming =>
      (status == AppointmentStatus.pending ||
          status == AppointmentStatus.confirmed) &&
      dateTime.isAfter(DateTime.now());

  /// Only pending or confirmed appointments can be cancelled or rescheduled
  /// (P-009, P-010).
  bool get canBeChanged =>
      status == AppointmentStatus.pending ||
      status == AppointmentStatus.confirmed;

  /// Whether this appointment takes the time slot, so it cannot be booked
  /// twice. Cancelled and rejected ones free the slot again.
  bool get blocksSlot =>
      status != AppointmentStatus.cancelled &&
      status != AppointmentStatus.rejected;

  factory AppointmentModel.fromMap(String id, Map<String, dynamic> map) {
    return AppointmentModel(
      id: id,
      patientId: map['patientId'] ?? '',
      doctorId: map['doctorId'] ?? '',
      date: parseDate(map['date']) ?? DateTime.now(),
      time: map['time'] ?? '00:00',
      reason: map['reason'] ?? '',
      status: AppointmentStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => AppointmentStatus.pending,
      ),
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'doctorId': doctorId,
      'date': DateTime(date.year, date.month, date.day),
      'time': time,
      'reason': reason,
      'status': status.name,
      'createdAt': createdAt,
    };
  }

  AppointmentModel copyWith({
    DateTime? date,
    String? time,
    String? reason,
    AppointmentStatus? status,
  }) {
    return AppointmentModel(
      id: id,
      patientId: patientId,
      doctorId: doctorId,
      date: date ?? this.date,
      time: time ?? this.time,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  @override
  String toString() =>
      'AppointmentModel($id, ${date.toIso8601String().split('T').first} $time, ${status.name})';
}
