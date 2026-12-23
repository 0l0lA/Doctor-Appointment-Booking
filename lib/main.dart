import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'models/models.dart';
import 'services/auth_service.dart';
import 'editor.dart';
import 'clinic.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MediBook',
    theme: ThemeData(
      colorSchemeSeed: Colors.teal,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, session) {
        if (session.connectionState == ConnectionState.waiting) {
          return const Loading();
        }
        final uid = session.data?.uid;
        if (uid == null) return const Login();
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          key: ValueKey(uid),
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Loading();
            }
            final data = snapshot.data?.data();
            final user = data == null ? null : UserModel.fromMap(uid, data);
            if (user == null || !user.isActive || snapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user == null
                            ? 'Waiting for account profile…'
                            : 'Account unavailable',
                      ),
                      TextButton(
                        onPressed: AuthService().logout,
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return Clinic(key: ValueKey((uid, user.role)), user: user);
          },
        );
      },
    ),
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  bool register = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            children: [
              const Icon(Icons.local_hospital_outlined, size: 48),
              Text(
                'MediBook',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Editor(
                key: ValueKey(register),
                label: register ? 'Create account' : 'Sign in',
                fields: {
                  if (register) ...{'Name': '', 'Phone': ''},
                  'Email': '',
                  'Password': '',
                  if (register) 'Confirm password': '',
                },
                save: (v) async {
                  if (register) {
                    await AuthService().registerPatient(
                      name: v['Name']!,
                      phoneNumber: v['Phone']!,
                      email: v['Email']!,
                      password: v['Password']!,
                    );
                  } else {
                    await AuthService().login(
                      email: v['Email']!,
                      password: v['Password']!,
                    );
                  }
                },
              ),
              TextButton(
                onPressed: () => setState(() => register = !register),
                child: Text(
                  register ? 'Back to sign in' : 'Register as a patient',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
