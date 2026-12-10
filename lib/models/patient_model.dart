import 'model_utils.dart';

/// A patient (table `Patients` in the Stage 1 mapping,
/// Firestore collection: `patients`).
///
/// P_ID PK, U_ID FK -> Users, Date_Of_Birth, Gender, City.
///
/// The name, email and phone of the patient are in the linked `users`
/// document (`userId`).
class PatientModel {
  final String id;
  final String userId;
  final DateTime? dateOfBirth;

  /// "male" or "female".
  final String gender;
  final String city;

  const PatientModel({
    required this.id,
    required this.userId,
    this.dateOfBirth,
    this.gender = '',
    this.city = '',
  });

  /// Age in full years, or null if the date of birth is not set.
  int? get age {
    final dob = dateOfBirth;
    if (dob == null) return null;
    final now = DateTime.now();
    var years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years;
  }

  factory PatientModel.fromMap(String id, Map<String, dynamic> map) {
    return PatientModel(
      id: id,
      userId: map['userId'] ?? '',
      dateOfBirth: parseDate(map['dateOfBirth']),
      gender: map['gender'] ?? '',
      city: map['city'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'dateOfBirth': dateOfBirth,
      'gender': gender,
      'city': city,
    };
  }

  PatientModel copyWith({DateTime? dateOfBirth, String? gender, String? city}) {
    return PatientModel(
      id: id,
      userId: userId,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      city: city ?? this.city,
    );
  }

  @override
  String toString() => 'PatientModel($id, user: $userId)';
}
