import 'model_utils.dart';

/// A visit that happened (table `Visits` in the Stage 1 mapping,
/// Firestore collection: `visits`).
///
/// V_ID PK, AP_ID FK -> Appointments (1 to 1), Visit_Date, Visit_Time,
/// Reason, Doctor_Notes.
///
/// The doctor saves it after the appointment (T-018), and sees the past
/// visits of a patient (US-023).
class VisitModel {
  final String id;
  final String appointmentId;

  /// The day of the visit (time part ignored).
  final DateTime visitDate;

  /// "HH:mm", 24-hour, e.g. "10:30".
  final String visitTime;

  final String reason;
  final String doctorNotes;

  const VisitModel({
    required this.id,
    required this.appointmentId,
    required this.visitDate,
    required this.visitTime,
    this.reason = '',
    this.doctorNotes = '',
  });

  factory VisitModel.fromMap(String id, Map<String, dynamic> map) {
    return VisitModel(
      id: id,
      appointmentId: map['appointmentId'] ?? '',
      visitDate: parseDate(map['visitDate']) ?? DateTime.now(),
      visitTime: map['visitTime'] ?? '00:00',
      reason: map['reason'] ?? '',
      doctorNotes: map['doctorNotes'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'appointmentId': appointmentId,
      'visitDate': DateTime(visitDate.year, visitDate.month, visitDate.day),
      'visitTime': visitTime,
      'reason': reason,
      'doctorNotes': doctorNotes,
    };
  }

  VisitModel copyWith({
    DateTime? visitDate,
    String? visitTime,
    String? reason,
    String? doctorNotes,
  }) {
    return VisitModel(
      id: id,
      appointmentId: appointmentId,
      visitDate: visitDate ?? this.visitDate,
      visitTime: visitTime ?? this.visitTime,
      reason: reason ?? this.reason,
      doctorNotes: doctorNotes ?? this.doctorNotes,
    );
  }

  @override
  String toString() => 'VisitModel($id, appointment: $appointmentId)';
}
