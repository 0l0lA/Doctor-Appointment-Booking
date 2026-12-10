/// One working period of a doctor on a day of the week (table
/// `Availability` in the Stage 1 mapping, Firestore collection:
/// `availability`).
///
/// AV_ID PK, D_ID FK -> Doctors, Day_Of_Week, Start_Time, End_Time,
/// Is_Active.
///
/// Example: Sunday 09:00 - 17:00. A doctor can have several rows,
/// one or more per day.
class AvailabilityModel {
  final String id;
  final String doctorId;

  /// 1 = Monday ... 7 = Sunday, the same as `DateTime.weekday`.
  final int dayOfWeek;

  /// "HH:mm", 24-hour, e.g. "09:00".
  final String startTime;

  /// "HH:mm", 24-hour, e.g. "17:30".
  final String endTime;

  final bool isActive;

  const AvailabilityModel({
    required this.id,
    required this.doctorId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.isActive = true,
  });

  static const dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  String get dayName => dayNames[dayOfWeek - 1];

  /// Start time as minutes after midnight, e.g. "09:30" -> 570.
  int get startMinutes => timeToMinutes(startTime);

  /// End time as minutes after midnight.
  int get endMinutes => timeToMinutes(endTime);

  /// Converts "HH:mm" to minutes after midnight.
  static int timeToMinutes(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  /// Converts minutes after midnight to "HH:mm".
  static String minutesToTime(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  factory AvailabilityModel.fromMap(String id, Map<String, dynamic> map) {
    return AvailabilityModel(
      id: id,
      doctorId: map['doctorId'] ?? '',
      dayOfWeek: map['dayOfWeek'] ?? 1,
      startTime: map['startTime'] ?? '09:00',
      endTime: map['endTime'] ?? '17:00',
      isActive: map['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'doctorId': doctorId,
      'dayOfWeek': dayOfWeek,
      'startTime': startTime,
      'endTime': endTime,
      'isActive': isActive,
    };
  }

  AvailabilityModel copyWith({
    int? dayOfWeek,
    String? startTime,
    String? endTime,
    bool? isActive,
  }) {
    return AvailabilityModel(
      id: id,
      doctorId: doctorId,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() =>
      'AvailabilityModel($doctorId, $dayName $startTime-$endTime)';
}
