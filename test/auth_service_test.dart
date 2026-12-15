import 'package:doctor_appointment_booking/models/models.dart';
import 'package:doctor_appointment_booking/services/auth_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  /// A Firebase Auth fake with one existing account `uid`.
  MockFirebaseAuth authWithUser(String uid) {
    return MockFirebaseAuth(
      mockUser: MockUser(uid: uid, email: '$uid@medibook.app'),
    );
  }

  /// Makes [method] of the fake [auth] throw a Firebase error [code].
  void throwOn(MockFirebaseAuth auth, Symbol method, String code) {
    whenCalling(
      Invocation.method(method, null),
    ).on(auth).thenThrow(FirebaseAuthException(code: code));
  }

  Future<void> addUser(
    String uid,
    UserRole role, {
    UserStatus status = UserStatus.active,
  }) {
    return db
        .collection('users')
        .doc(uid)
        .set(
          UserModel(
            id: uid,
            name: 'Test $uid',
            email: '$uid@medibook.app',
            phoneNumber: '+962790000000',
            role: role,
            status: status,
            createdAt: DateTime(2026, 12, 1),
          ).toMap(),
        );
  }

  group('registerPatient', () {
    test('creates the users and patients documents', () async {
      final auth = MockFirebaseAuth();
      final service = AuthService(auth: auth, firestore: db);

      final user = await service.registerPatient(
        name: ' Lina Mansour ',
        email: 'lina@mail.com',
        phoneNumber: '+962795550148',
        password: 'secret123',
      );

      expect(user.role, UserRole.patient);
      expect(user.name, 'Lina Mansour');
      expect(auth.currentUser?.uid, user.id);

      final userDoc = await db.collection('users').doc(user.id).get();
      expect(userDoc.data()!['role'], 'patient');
      expect(userDoc.data()!['status'], 'active');
      expect(userDoc.data()!['email'], 'lina@mail.com');
      expect(userDoc.data()!.containsKey('password'), isFalse);

      final patientDoc = await db.collection('patients').doc(user.id).get();
      expect(patientDoc.exists, isTrue);
      expect(patientDoc.data()!['userId'], user.id);
    });

    test('gives a clear message when the email is taken', () async {
      final auth = MockFirebaseAuth();
      throwOn(auth, #createUserWithEmailAndPassword, 'email-already-in-use');
      final service = AuthService(auth: auth, firestore: db);

      expect(
        () => service.registerPatient(
          name: 'Lina',
          email: 'lina@mail.com',
          phoneNumber: '+962795550148',
          password: 'secret123',
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'email-already-in-use',
          ),
        ),
      );
    });
  });

  group('login', () {
    test('returns the user with their role', () async {
      await addUser('p1', UserRole.patient);
      final service = AuthService(auth: authWithUser('p1'), firestore: db);

      final user = await service.login(
        email: 'p1@medibook.app',
        password: 'secret123',
      );

      expect(user.id, 'p1');
      expect(user.isPatient, isTrue);
    });

    test('lets a doctor in on the doctor login', () async {
      await addUser('d1', UserRole.doctor);
      final service = AuthService(auth: authWithUser('d1'), firestore: db);

      final user = await service.login(
        email: 'd1@medibook.app',
        password: 'secret123',
        expectedRole: UserRole.doctor,
      );

      expect(user.isDoctor, isTrue);
    });

    test('stops a patient on the doctor login and signs them out', () async {
      await addUser('p1', UserRole.patient);
      final auth = authWithUser('p1');
      final service = AuthService(auth: auth, firestore: db);

      await expectLater(
        service.login(
          email: 'p1@medibook.app',
          password: 'secret123',
          expectedRole: UserRole.doctor,
        ),
        throwsA(
          isA<AuthException>().having((e) => e.code, 'code', 'wrong-role'),
        ),
      );
      expect(auth.currentUser, isNull);
    });

    test('stops a deactivated account and signs it out', () async {
      await addUser('p1', UserRole.patient, status: UserStatus.disabled);
      final auth = authWithUser('p1');
      final service = AuthService(auth: auth, firestore: db);

      await expectLater(
        service.login(email: 'p1@medibook.app', password: 'secret123'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'account-disabled',
          ),
        ),
      );
      expect(auth.currentUser, isNull);
    });

    test('stops an account with no users document', () async {
      final auth = authWithUser('ghost');
      final service = AuthService(auth: auth, firestore: db);

      await expectLater(
        service.login(email: 'ghost@medibook.app', password: 'secret123'),
        throwsA(
          isA<AuthException>().having((e) => e.code, 'code', 'profile-missing'),
        ),
      );
      expect(auth.currentUser, isNull);
    });

    test('saves the admin last login', () async {
      await addUser('a1', UserRole.admin);
      final service = AuthService(auth: authWithUser('a1'), firestore: db);

      await service.login(
        email: 'a1@medibook.app',
        password: 'secret123',
        expectedRole: UserRole.admin,
      );

      final adminDoc = await db.collection('admins').doc('a1').get();
      expect(adminDoc.data()!['userId'], 'a1');
      expect(adminDoc.data()!['lastLogin'], isNotNull);
    });

    test('gives a clear message for a wrong password', () async {
      final auth = authWithUser('p1');
      throwOn(auth, #signInWithEmailAndPassword, 'invalid-credential');
      final service = AuthService(auth: auth, firestore: db);

      expect(
        () => service.login(email: 'p1@medibook.app', password: 'wrong'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.code, 'code', 'wrong-credentials')
              .having(
                (e) => e.message,
                'message',
                'The email or password is not correct.',
              ),
        ),
      );
    });
  });

  group('logout and current user', () {
    test('getCurrentUser returns the user, logout clears it', () async {
      await addUser('p1', UserRole.patient);
      final auth = authWithUser('p1');
      final service = AuthService(auth: auth, firestore: db);
      await service.login(email: 'p1@medibook.app', password: 'secret123');

      expect((await service.getCurrentUser())?.id, 'p1');

      await service.logout();

      expect(service.currentFirebaseUser, isNull);
      expect(await service.getCurrentUser(), isNull);
    });
  });

  group('sendPasswordResetEmail', () {
    test('does not say whether the email has an account', () async {
      final auth = MockFirebaseAuth();
      throwOn(auth, #sendPasswordResetEmail, 'user-not-found');
      final service = AuthService(auth: auth, firestore: db);

      await expectLater(
        service.sendPasswordResetEmail('nobody@mail.com'),
        completes,
      );
    });

    test('reports an invalid email', () async {
      final auth = MockFirebaseAuth();
      throwOn(auth, #sendPasswordResetEmail, 'invalid-email');
      final service = AuthService(auth: auth, firestore: db);

      expect(
        () => service.sendPasswordResetEmail('not-an-email'),
        throwsA(
          isA<AuthException>().having((e) => e.code, 'code', 'invalid-email'),
        ),
      );
    });
  });

  group('AuthException.fromFirebase', () {
    test('maps Firebase codes to clear messages', () {
      AuthException map(String code) =>
          AuthException.fromFirebase(FirebaseAuthException(code: code));

      expect(map('user-not-found').code, 'wrong-credentials');
      expect(map('wrong-password').code, 'wrong-credentials');
      expect(map('weak-password').code, 'weak-password');
      expect(map('user-disabled').code, 'account-disabled');
      expect(map('network-request-failed').code, 'network');
      expect(map('something-new').message, isNotEmpty);
    });
  });
}
