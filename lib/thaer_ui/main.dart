import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../firebase_options.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/error_messages.dart';
import 'design.dart';
import 'screens.dart';

/// Optional entry point for the Stage 2 screens.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const BookingApp());
}

class BookingApp extends StatelessWidget {
  const BookingApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MediBook',
    theme: clinicTheme(),
    home: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, auth) {
        if (auth.hasError) return SessionNotice(errorMessage(auth.error!));
        if (auth.connectionState == ConnectionState.waiting) {
          return const Loading();
        }
        final id = auth.data?.uid;
        if (id == null) return const Welcome();
        return ProfileScreen(key: ValueKey(id), id: id);
      },
    ),
  );
}

/// Listen for activation, role changes and the profile created during sign-up.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final records = FirebaseFirestore.instance.collection('users');
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: records.doc(id).snapshots(),
      builder: (context, profile) {
        if (profile.hasError) {
          return SessionNotice(errorMessage(profile.error!));
        }
        if (profile.connectionState == ConnectionState.waiting) {
          return const Loading();
        }
        final data = profile.data?.data();
        if (data == null) {
          return const SessionNotice('Waiting for account profile…');
        }
        final current = UserModel.fromMap(id, data);
        if (!current.isActive) {
          return const SessionNotice('Account unavailable');
        }
        return Clinic(key: ValueKey(current.role), user: current);
      },
    );
  }
}

class SessionNotice extends StatelessWidget {
  const SessionNotice(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          TextButton(
            onPressed: () => AuthService().logout(),
            child: const Text('Sign out'),
          ),
        ],
      ),
    ),
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [Brand(), CircularProgressIndicator()],
      ),
    ),
  );
}

enum _Mode { login, register, reset }

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  var mode = _Mode.login;
  void show(_Mode next) => setState(() => mode = next);

  Future<void> submit(Map<String, String> input) async {
    final service = AuthService();
    final email = input['Email']!.trim();
    switch (mode) {
      case _Mode.login:
        await service.login(email: email, password: input['Password']!);
      case _Mode.register:
        await service.registerPatient(
          email: email,
          password: input['Password']!,
          name: input['Name']!,
          phoneNumber: input['Phone']!,
        );
      case _Mode.reset:
        await service.sendPasswordResetEmail(email);
        if (!mounted) return;
        show(_Mode.login);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Check your inbox for a reset link.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final registering = mode == _Mode.register;
    final resetting = mode == _Mode.reset;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const Brand(),
                  if (resetting) ...[
                    const Text(
                      'Reset your password',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Text(
                      'Enter your account email to request a reset link.',
                    ),
                  ],
                  ClinicForm(
                    key: ValueKey(mode),
                    label: switch (mode) {
                      _Mode.login => 'Sign in',
                      _Mode.register => 'Create account',
                      _Mode.reset => 'Send reset link',
                    },
                    fields: {
                      if (registering) ...{'Name': '', 'Phone': ''},
                      'Email': '',
                      if (!resetting) 'Password': '',
                      if (registering) 'Confirm password': '',
                    },
                    save: submit,
                  ),
                  if (mode == _Mode.login) ...[
                    TextButton(
                      onPressed: () => show(_Mode.reset),
                      child: const Text('Forgot password?'),
                    ),
                    TextButton(
                      onPressed: () => show(_Mode.register),
                      child: const Text('Register as a patient'),
                    ),
                  ] else
                    TextButton(
                      onPressed: () => show(_Mode.login),
                      child: const Text('Back to sign in'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  bool started = false;
  @override
  Widget build(BuildContext context) => started
      ? const Login()
      : Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    children: [
                      const Brand(),
                      Text(
                        'Plan your next visit',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 20),
                      const ListTile(
                        leading: Icon(Icons.person_search_outlined),
                        title: Text('Find a doctor'),
                        subtitle: Text('Compare profiles and available times.'),
                      ),
                      const ListTile(
                        leading: Icon(Icons.event_available),
                        title: Text('Book a visit'),
                        subtitle: Text(
                          'Track your request or change the time.',
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () => setState(() => started = true),
                        child: const Text('Get started'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
}
