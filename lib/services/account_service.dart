import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'auth_exception.dart';

class AccountService {
  final FirebaseFirestore db;
  AccountService({FirebaseFirestore? firestore})
    : db = firestore ?? FirebaseFirestore.instance;

  Future<void> addDoctor({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String bio,
    required String adminId,
  }) async {
    // Isolate account creation so the primary session stays signed in as admin.
    final app = await Firebase.initializeApp(
      name: 'doctor-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      try {
        final batch = db.batch();
        batch.set(
          db.collection('users').doc(user.uid),
          UserModel(
            id: user.uid,
            name: name.trim(),
            email: email.trim(),
            phoneNumber: phone.trim(),
            role: UserRole.doctor,
            createdAt: DateTime.now(),
          ).toMap(),
        );
        batch.set(
          db.collection('doctors').doc(user.uid),
          DoctorModel(
            id: user.uid,
            userId: user.uid,
            adminId: adminId,
            bio: bio.trim(),
          ).toMap(),
        );
        await batch.commit();
      } catch (_) {
        await user.delete();
        rethrow;
      }
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromFirebase(e);
    } finally {
      try {
        await auth.signOut();
      } finally {
        await app.delete();
      }
    }
  }

  Future<void> editDoctor(
    String id, {
    required String name,
    required String phone,
    required String bio,
  }) async {
    final batch = db.batch();
    batch.update(db.collection('users').doc(id), {
      'name': name.trim(),
      'phoneNumber': phone.trim(),
    });
    batch.update(db.collection('doctors').doc(id), {'bio': bio.trim()});
    await batch.commit();
  }

  // Retain the disabled identity for historical appointments.
  Future<void> removeDoctor(String id) => db.runTransaction((tx) async {
    final doctor = db.collection('doctors').doc(id);
    if (!(await tx.get(doctor)).exists) throw StateError('Missing doctor');
    tx.delete(doctor);
    tx.update(db.collection('users').doc(id), {
      'status': 'disabled',
      'removed': true,
    });
  });

  Future<void> setActive(String id, bool active) => db.runTransaction((
    tx,
  ) async {
    final ref = db.collection('users').doc(id);
    final data = (await tx.get(ref)).data();
    if (data == null || data['role'] == 'admin' || data['removed'] == true) {
      throw StateError('Invalid account');
    }
    tx.update(ref, {'status': active ? 'active' : 'disabled'});
  });
}
