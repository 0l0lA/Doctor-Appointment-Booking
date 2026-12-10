import 'model_utils.dart';

/// A clinic doctor (table `Doctors` in the Stage 1 mapping,
/// Firestore collection: `doctors`).
///
/// D_ID PK, U_ID FK -> Users, A_ID FK -> Admins (the admin who added
/// the doctor), Bio, Experience_Years, Fee.
///
/// The name, email and phone of the doctor are in the linked `users`
/// document (`userId`).
class DoctorModel {
  final String id;
  final String userId;
  final String adminId;
  final String bio;
  final int experienceYears;

  /// Fee in JOD, paid at the clinic.
  final double fee;

  const DoctorModel({
    required this.id,
    required this.userId,
    required this.adminId,
    this.bio = '',
    this.experienceYears = 0,
    this.fee = 0,
  });

  factory DoctorModel.fromMap(String id, Map<String, dynamic> map) {
    return DoctorModel(
      id: id,
      userId: map['userId'] ?? '',
      adminId: map['adminId'] ?? '',
      bio: map['bio'] ?? '',
      experienceYears: parseInt(map['experienceYears']),
      fee: parseDouble(map['fee']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'adminId': adminId,
      'bio': bio,
      'experienceYears': experienceYears,
      'fee': fee,
    };
  }

  DoctorModel copyWith({String? bio, int? experienceYears, double? fee}) {
    return DoctorModel(
      id: id,
      userId: userId,
      adminId: adminId,
      bio: bio ?? this.bio,
      experienceYears: experienceYears ?? this.experienceYears,
      fee: fee ?? this.fee,
    );
  }

  @override
  String toString() => 'DoctorModel($id, user: $userId)';
}
