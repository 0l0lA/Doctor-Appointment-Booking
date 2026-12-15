import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// An error in the profile form, with a message the screen can show.
class ProfileException implements Exception {
  final String code;
  final String message;

  const ProfileException(this.code, this.message);

  @override
  String toString() => 'ProfileException($code): $message';
}

/// A patient with the linked user (My profile, figure 25).
class PatientProfile {
  final UserModel user;
  final PatientModel patient;

  const PatientProfile({required this.user, required this.patient});
}

/// Edit profile for the patient and the doctor (task T-019, US-003,
/// US-016, report P-003, D-002, figure 26).
///
/// The name and phone are in `users/{uid}`, the rest in `patients/{uid}`
/// or `doctors/{uid}`. Both documents are saved in one batch, so the
/// profile is never half saved.
///
/// The email is not changed here: Firebase Authentication must confirm a
/// new email first.
class ProfileService {
  ProfileService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> _patient(String uid) =>
      _db.collection('patients').doc(uid);
  DocumentReference<Map<String, dynamic>> _doctor(String uid) =>
      _db.collection('doctors').doc(uid);

  static final _phonePattern = RegExp(r'^\+?[0-9 ]{7,15}$');

  /// The patient's user and patient data, or null if there is no user.
  /// A patient with no `patients` document gets an empty one.
  Future<PatientProfile?> getPatientProfile(String uid) async {
    final userDoc = await _user(uid).get();
    final userData = userDoc.data();
    if (userData == null) return null;
    final patientDoc = await _patient(uid).get();
    return PatientProfile(
      user: UserModel.fromMap(uid, userData),
      patient: PatientModel.fromMap(uid, {
        'userId': uid,
        ...?patientDoc.data(),
      }),
    );
  }

  /// Saves the patient's edit profile form. Only the values passed are
  /// changed.
  Future<void> updatePatientProfile(
    String uid, {
    String? name,
    String? phoneNumber,
    DateTime? dateOfBirth,
    String? gender,
    String? city,
  }) async {
    final userChanges = _userChanges(name: name, phoneNumber: phoneNumber);

    final patientChanges = <String, dynamic>{'userId': uid};
    if (dateOfBirth != null) {
      final dob = DateTime(
        dateOfBirth.year,
        dateOfBirth.month,
        dateOfBirth.day,
      );
      if (dob.isAfter(DateTime.now())) {
        throw const ProfileException(
          'bad-date-of-birth',
          'The date of birth cannot be in the future.',
        );
      }
      patientChanges['dateOfBirth'] = dob;
    }
    if (gender != null) {
      if (gender != 'male' && gender != 'female') {
        throw const ProfileException(
          'bad-gender',
          'Please choose male or female.',
        );
      }
      patientChanges['gender'] = gender;
    }
    if (city != null) patientChanges['city'] = city.trim();

    final batch = _db.batch();
    if (userChanges.isNotEmpty) batch.update(_user(uid), userChanges);
    batch.set(_patient(uid), patientChanges, SetOptions(merge: true));
    await batch.commit();
  }

  /// Saves the doctor's edit profile form. Only the values passed are
  /// changed.
  Future<void> updateDoctorProfile(
    String uid, {
    String? name,
    String? phoneNumber,
    String? bio,
    int? experienceYears,
    double? fee,
  }) async {
    final userChanges = _userChanges(name: name, phoneNumber: phoneNumber);

    final doctorChanges = <String, dynamic>{};
    if (bio != null) doctorChanges['bio'] = bio.trim();
    if (experienceYears != null) {
      if (experienceYears < 0 || experienceYears > 70) {
        throw const ProfileException(
          'bad-experience',
          'Please enter the years of experience (0 to 70).',
        );
      }
      doctorChanges['experienceYears'] = experienceYears;
    }
    if (fee != null) {
      if (fee < 0) {
        throw const ProfileException(
          'bad-fee',
          'The fee cannot be less than 0.',
        );
      }
      doctorChanges['fee'] = fee;
    }

    final batch = _db.batch();
    if (userChanges.isNotEmpty) batch.update(_user(uid), userChanges);
    if (doctorChanges.isNotEmpty) batch.update(_doctor(uid), doctorChanges);
    await batch.commit();
  }

  Map<String, dynamic> _userChanges({String? name, String? phoneNumber}) {
    final changes = <String, dynamic>{};
    if (name != null) {
      if (name.trim().length < 2) {
        throw const ProfileException(
          'bad-name',
          'Please enter your full name.',
        );
      }
      changes['name'] = name.trim();
    }
    if (phoneNumber != null) {
      final phone = phoneNumber.trim();
      if (!_phonePattern.hasMatch(phone)) {
        throw const ProfileException(
          'bad-phone',
          'Please enter a valid phone number, for example +962 79 555 0148.',
        );
      }
      changes['phoneNumber'] = phone;
    }
    return changes;
  }
}
