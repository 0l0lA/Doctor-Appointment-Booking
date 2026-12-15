import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// A clinic doctor with the linked user (name, email, phone and status).
///
/// The `doctors` document has the professional data (bio, experience,
/// fee) and the `users` document has the rest (Stage 1 mapping, section
/// 3.1). The screens need both, so this class keeps them together.
class ClinicDoctor {
  final DoctorModel doctor;
  final UserModel user;

  const ClinicDoctor({required this.doctor, required this.user});

  String get id => doctor.id;
  String get name => user.name;
  String get email => user.email;
  String get phoneNumber => user.phoneNumber;
  String get bio => doctor.bio;
  int get experienceYears => doctor.experienceYears;
  double get fee => doctor.fee;
  bool get isActive => user.isActive;

  /// Two letters for the avatar, e.g. "Rania Nasser" -> "RN".
  String get initials {
    final parts = name
        .replaceFirst(RegExp(r'^Dr\.?\s+', caseSensitive: false), '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  String toString() => 'ClinicDoctor($id, $name)';
}

/// Saves and loads the clinic doctors from Firestore (task T-009, US-005).
///
/// Used by the doctors list and doctor profile screens (T-008, T-010),
/// the doctor edit profile (T-019) and the admin add or edit doctor
/// screens (T-020, T-021).
///
/// The doctor document id is the doctor's Firebase Auth uid, the same as
/// `users/{uid}`.
class DoctorService {
  DoctorService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _doctors =>
      _db.collection('doctors');
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// All clinic doctors, sorted by name. By default only doctors whose
  /// account is active (the admin can deactivate accounts, US-029).
  Future<List<ClinicDoctor>> getDoctors({bool activeOnly = true}) async {
    final snapshot = await _doctors.get();
    return _withUsers(snapshot.docs, activeOnly: activeOnly);
  }

  /// Same as [getDoctors], and emits again each time a doctor is added,
  /// edited or removed.
  Stream<List<ClinicDoctor>> watchDoctors({bool activeOnly = true}) {
    return _doctors.snapshots().asyncMap(
      (snapshot) => _withUsers(snapshot.docs, activeOnly: activeOnly),
    );
  }

  /// One doctor for the doctor profile screen (P-005, figure 18), or null
  /// if there is no such doctor.
  Future<ClinicDoctor?> getDoctor(String doctorId) async {
    final doc = await _doctors.doc(doctorId).get();
    final data = doc.data();
    if (data == null) return null;
    final doctor = DoctorModel.fromMap(doc.id, data);
    final user = await _loadUser(doctor.userId);
    if (user == null) return null;
    return ClinicDoctor(doctor: doctor, user: user);
  }

  /// Saves the professional data of a doctor (bio, experience, fee).
  /// Creates the document if it does not exist yet.
  Future<void> saveDoctor(DoctorModel doctor) {
    return _doctors.doc(doctor.id).set(doctor.toMap(), SetOptions(merge: true));
  }

  Future<List<ClinicDoctor>> _withUsers(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
    required bool activeOnly,
  }) async {
    final doctors = docs.map((d) => DoctorModel.fromMap(d.id, d.data()));
    final result = <ClinicDoctor>[];
    await Future.wait(
      doctors.map((doctor) async {
        final user = await _loadUser(doctor.userId);
        if (user == null) return;
        if (activeOnly && !user.isActive) return;
        result.add(ClinicDoctor(doctor: doctor, user: user));
      }),
    );
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  Future<UserModel?> _loadUser(String userId) async {
    if (userId.isEmpty) return null;
    final doc = await _users.doc(userId).get();
    final data = doc.data();
    if (data == null) return null;
    return UserModel.fromMap(doc.id, data);
  }
}
