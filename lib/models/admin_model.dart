import 'model_utils.dart';

/// An admin (table `Admins` in the Stage 1 mapping,
/// Firestore collection: `admins`).
///
/// A_ID PK, U_ID FK -> Users, Last_Login.
class AdminModel {
  final String id;
  final String userId;
  final DateTime? lastLogin;

  const AdminModel({
    required this.id,
    required this.userId,
    this.lastLogin,
  });

  factory AdminModel.fromMap(String id, Map<String, dynamic> map) {
    return AdminModel(
      id: id,
      userId: map['userId'] ?? '',
      lastLogin: parseDate(map['lastLogin']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'lastLogin': lastLogin,
    };
  }

  AdminModel copyWith({DateTime? lastLogin}) {
    return AdminModel(
      id: id,
      userId: userId,
      lastLogin: lastLogin ?? this.lastLogin,
    );
  }

  @override
  String toString() => 'AdminModel($id, user: $userId)';
}
