import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/models.dart';
import 'auth_exception.dart';

export 'auth_exception.dart';

/// Register, login, logout and reset password with Firebase Authentication
/// (task T-006: US-001, US-002, US-015, US-024).
///
/// Firebase Authentication keeps the email and password. The rest of the
/// user is in Firestore, following the Stage 1 mapping (section 3.1):
///
/// * `users/{uid}`    -> [UserModel] (name, email, phone, role, status)
/// * `patients/{uid}` -> [PatientModel], made when a patient registers
/// * `admins/{uid}`   -> [AdminModel], `lastLogin` is updated on login
///
/// The id of the role document (`patients`, `doctors`, `admins`) is the
/// same Firebase Auth uid as the `users` document, so one uid finds both.
///
/// Only patients register in the app. Doctor accounts are made by the
/// admin (report D-001, A-004) and admin accounts are made in the
/// Firebase console.
class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _patients =>
      _db.collection('patients');
  CollectionReference<Map<String, dynamic>> get _admins =>
      _db.collection('admins');

  /// The signed-in Firebase user, or null.
  User? get currentFirebaseUser => _auth.currentUser;

  /// Emits the signed-in [UserModel] each time the login state changes,
  /// and null after logout. Use it to choose the first screen (patient
  /// home, doctor dashboard or admin dashboard).
  Stream<UserModel?> userChanges() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      final doc = await _users.doc(user.uid).get();
      final data = doc.data();
      if (data == null) return null;
      return UserModel.fromMap(doc.id, data);
    });
  }

  /// Loads the [UserModel] of the signed-in user, or null if nobody is
  /// signed in.
  Future<UserModel?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _users.doc(user.uid).get();
    final data = doc.data();
    if (data == null) return null;
    return UserModel.fromMap(doc.id, data);
  }

  /// Creates a patient account (US-001, report figure 13).
  ///
  /// Makes the Firebase Auth account, then the `users` and `patients`
  /// documents. If saving to Firestore fails, the Auth account is deleted
  /// again so the user can try the same email later.
  Future<UserModel> registerPatient({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final UserCredential credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromFirebase(e);
    }

    final user = credential.user!;
    final model = UserModel(
      id: user.uid,
      name: name.trim(),
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      role: UserRole.patient,
      createdAt: DateTime.now(),
    );
    final patient = PatientModel(id: user.uid, userId: user.uid);

    try {
      final batch = _db.batch();
      batch.set(_users.doc(user.uid), model.toMap());
      batch.set(_patients.doc(user.uid), patient.toMap());
      await batch.commit();
      await user.updateDisplayName(model.name);
    } catch (_) {
      await user.delete();
      throw const AuthException(
        'register-failed',
        'We could not create your account. Please try again.',
      );
    }
    return model;
  }

  /// Signs in with email and password (US-002, US-015, US-024).
  ///
  /// Pass [expectedRole] from a login screen that is only for one role, for
  /// example [UserRole.doctor] on the doctor login (figure 15). A user with
  /// another role is signed out again and gets [AuthException.wrongRole].
  ///
  /// A deactivated account (US-029) is signed out again and gets
  /// [AuthException.accountDisabled].
  Future<UserModel> login({
    required String email,
    required String password,
    UserRole? expectedRole,
  }) async {
    final UserCredential credential;
    try {
      credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromFirebase(e);
    }

    final uid = credential.user!.uid;
    final doc = await _users.doc(uid).get();
    final data = doc.data();
    if (data == null) {
      await _auth.signOut();
      throw AuthException.profileMissing();
    }

    final model = UserModel.fromMap(uid, data);
    if (!model.isActive) {
      await _auth.signOut();
      throw AuthException.accountDisabled();
    }
    if (expectedRole != null && model.role != expectedRole) {
      await _auth.signOut();
      throw AuthException.wrongRole();
    }

    if (model.isAdmin) {
      await _admins.doc(uid).set({
        'userId': uid,
        'lastLogin': DateTime.now(),
      }, SetOptions(merge: true));
    }
    return model;
  }

  /// Signs the user out.
  Future<void> logout() => _auth.signOut();

  /// Sends an email with a link to choose a new password (figure 14).
  ///
  /// Firebase sends a reset link by email, not a 4-digit code or an SMS.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Do not tell a stranger whether an email has an account.
      if (e.code == 'user-not-found') return;
      throw AuthException.fromFirebase(e);
    }
  }
}
