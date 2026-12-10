import 'model_utils.dart';

/// The role of a user in the app.
enum UserRole { patient, doctor, admin }

/// Whether the account can log in. The admin can disable accounts.
enum UserStatus { active, disabled }

/// A user of the app (table `Users` in the Stage 1 mapping,
/// Firestore collection: `users`).
///
/// U_ID PK, Name, Email, Password, Phone_Number, Role, Status, Created_At.
///
/// The document id is the Firebase Auth uid. The Password column is not
/// stored here: Firebase Authentication keeps it (report: "Firebase
/// Authentication and Cloud Firestore"), so it never sits in plain text
/// in the database.
class UserModel {
  final String id;
  final String name;
  final String email;
  final String phoneNumber;
  final UserRole role;
  final UserStatus status;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.role,
    this.status = UserStatus.active,
    required this.createdAt,
  });

  bool get isPatient => role == UserRole.patient;
  bool get isDoctor => role == UserRole.doctor;
  bool get isAdmin => role == UserRole.admin;
  bool get isActive => status == UserStatus.active;

  factory UserModel.fromMap(String id, Map<String, dynamic> map) {
    return UserModel(
      id: id,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      role: UserRole.values.firstWhere(
        (r) => r.name == map['role'],
        orElse: () => UserRole.patient,
      ),
      status: UserStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => UserStatus.active,
      ),
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'phoneNumber': phoneNumber,
      'role': role.name,
      'status': status.name,
      'createdAt': createdAt,
    };
  }

  UserModel copyWith({
    String? name,
    String? email,
    String? phoneNumber,
    UserRole? role,
    UserStatus? status,
  }) {
    return UserModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  @override
  String toString() => 'UserModel($id, $name, ${role.name})';
}
