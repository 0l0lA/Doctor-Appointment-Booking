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
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    Startup(
      initialize: () async {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        return const BookingApp();
      },
    ),
  );
}

class Startup extends StatefulWidget {
  const Startup({super.key, required this.initialize});
  final Future<Widget> Function() initialize;
  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  late Future<Widget> ready = widget.initialize();
  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: ready,
    builder: (context, state) {
      if (state.hasData) return state.requireData;
      if (!state.hasError) return _app(const Loading());
      return _app(
        Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Brand(),
                const Text('Could not start MediBook.'),
                FilledButton(
                  onPressed: () {
                    final next = widget.initialize();
                    setState(() {
                      ready = next;
                    });
                  },
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

// A different session or role must discard all earlier detail routes and dialogs.
Widget _app(Widget home, {Key? key}) =>
    MaterialApp(key: key, title: 'MediBook', theme: clinicTheme(), home: home);

class BookingApp extends StatelessWidget {
  const BookingApp({super.key, this.auth, this.firestore});
  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final identity = auth ?? FirebaseAuth.instance;
    final db = firestore ?? FirebaseFirestore.instance;
    final service = AuthService(auth: identity, firestore: db);
    Widget notice(String message) =>
        _app(SessionNotice(message, onLogout: service.logout));
    return StreamBuilder<User?>(
      stream: identity.authStateChanges(),
      builder: (context, session) {
        if (session.hasError) return notice(errorMessage(session.error!));
        if (session.connectionState == ConnectionState.waiting) {
          return _app(const Loading());
        }
        final uid = session.data?.uid;
        if (uid == null) {
          return _app(
            Welcome(service: service),
            key: const ValueKey('signed-out'),
          );
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          key: ValueKey(uid),
          stream: db.collection('users').doc(uid).snapshots(),
          builder: (context, profile) {
            if (profile.hasError) return notice(errorMessage(profile.error!));
            if (profile.connectionState == ConnectionState.waiting) {
              return _app(const Loading());
            }
            final data = profile.data?.data();
            if (data == null) return notice('Waiting for account profile…');
            final user = UserModel.fromMap(uid, data);
            if (!user.isActive) return notice('Account unavailable');
            return _app(
              Clinic(user: user, firestore: db, onLogout: service.logout),
              key: ValueKey((uid, user.role)),
            );
          },
        );
      },
    );
  }
}

class SessionNotice extends StatelessWidget {
  const SessionNotice(this.message, {super.key, required this.onLogout});
  final VoidCallback onLogout;
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          TextButton(onPressed: onLogout, child: const Text('Sign out')),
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
  const Login({super.key, this.service});
  final AuthService? service;
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  var mode = _Mode.login;
  void show(_Mode next) => setState(() => mode = next);

  Future<void> submit(Map<String, String> input) async {
    final service = widget.service ?? AuthService();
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
  const Welcome({super.key, this.service});
  final AuthService? service;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  bool started = false;
  @override
  Widget build(BuildContext context) => started
      ? Login(service: widget.service)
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
