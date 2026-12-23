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
      waitForTap: true,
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
  const Startup({super.key, required this.initialize, this.waitForTap = false});
  final bool waitForTap;
  final Future<Widget> Function() initialize;
  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  bool continued = false;
  late Future<Widget> ready = widget.initialize();
  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: ready,
    builder: (context, state) {
      if (state.hasData) {
        if (widget.waitForTap && !continued) {
          return _app(Loading(onTap: () => setState(() => continued = true)));
        }
        return state.requireData;
      }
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
Widget _app(Widget home, {Key? key}) => MaterialApp(
  key: key,
  debugShowCheckedModeBanner: false,
  title: 'MediBook',
  theme: clinicTheme(),
  home: home,
);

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
  const Loading({super.key, this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Semantics(
      button: onTap != null,
      label: 'Continue to MediBook',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: BlueSurface(
          splash: true,
          SizedBox.expand(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CalendarMark(size: 104, light: true),
                    const SizedBox(height: 24),
                    Text('MediBook', style: bold(34, white)),
                    const SizedBox(height: 8),
                    Text('Care, booked in seconds', style: note(15, white)),
                    const SizedBox(height: 6),
                    Text(
                      'رعايتك بموعد أسرع',
                      textDirection: TextDirection.rtl,
                      style: note(15, white),
                    ),
                  ],
                ),
                Positioned(
                  bottom: MediaQuery.sizeOf(context).height < 560 ? 12 : 72,
                  child: Column(
                    children: [
                      const _Dots(0, light: true),
                      const SizedBox(height: 16),
                      Text(
                        onTap == null
                            ? 'Loading…'
                            : 'Version 1.0 · Tap to continue',
                        style: note(12, white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots(this.page, {this.light = false});
  final int page;
  final bool light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (int i = 0; i < 3; i++)
        Container(
          width: page == i ? 24 : 8,
          height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: i == page
                ? (light ? white : blue)
                : (light ? const Color(0x66ffffff) : const Color(0xffcbd5e1)),
            borderRadius: BorderRadius.circular(20),
          ),
        ),
    ],
  );
}

class Welcome extends StatefulWidget {
  const Welcome({super.key, this.service});
  final AuthService? service;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  bool started = false, arabic = false;
  int page = 0;
  void enter() => setState(() => started = true);
  @override
  Widget build(BuildContext context) {
    if (started) {
      return Login(
        service: widget.service,
        arabic: arabic,
        onBack: () => setState(() => started = false),
      );
    }
    final titles = arabic
        ? ['احجز مع أطباء عيادتنا', 'اختر اليوم والوقت', 'تابع مواعيدك']
        : [
            'Book with our clinic\ndoctors',
            'Choose a day and time',
            'Keep track of visits',
          ];
    final copy = arabic
        ? [
            'تعرّف على الأطباء واختر موعدًا متاحًا واحجز زيارتك في مكان واحد.',
            'راجع تفاصيل الموعد قبل إرسال طلب الحجز.',
            'تابع حالة الطلب وعدّل موعدك أو ألغِه.',
          ]
        : [
            'See our doctors, pick a free time and book your visit — all in one place.',
            'Review the date, time and doctor before sending your request.',
            'Open your bookings to review, change or cancel a visit.',
          ];
    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: white,
        body: _Frame(
          child: Column(
            children: [
              Row(
                children: [
                  const CalendarMark(size: 30),
                  const SizedBox(width: 8),
                  Text('MediBook', style: bold(16, blue)),
                  const Spacer(),
                  _Language(arabic, () => setState(() => arabic = !arabic)),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: enter,
                    child: Text(
                      arabic ? 'تخطَّ' : 'Skip',
                      style: strong(14, muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                fit: FlexFit.tight,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: OnboardingArt(page, arabic: arabic),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              _Dots(page),
              const SizedBox(height: 20),
              Text(titles[page], textAlign: TextAlign.center, style: bold(26)),
              const SizedBox(height: 12),
              Text(copy[page], style: note(14), textAlign: TextAlign.center),
              const SizedBox(height: 60),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      flex: 35,
                      child: OutlinedButton(
                        onPressed: enter,
                        child: Text(arabic ? 'تخطَّ' : 'Skip'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 65,
                      child: BlueButton(
                        page == 2
                            ? (arabic ? 'ابدأ' : 'Get started')
                            : (arabic ? 'التالي' : 'Next'),
                        page == 2 ? enter : () => setState(() => page++),
                        icon: Icons.arrow_forward,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child});
  final Widget child;
  static const double minHeight = 760;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, box) {
        final top = (58 - MediaQuery.paddingOf(context).top).clamp(16.0, 58.0);
        final bottom = (44 - MediaQuery.paddingOf(context).bottom).clamp(
          16.0,
          44.0,
        );
        final min =
            minHeight +
            (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 45.0) *
                22;
        return SingleChildScrollView(
          child: Center(
            child: SizedBox(
              width: 442,
              height: box.maxHeight < min ? min : box.maxHeight,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, top, 20, bottom),
                child: child,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _Language extends StatelessWidget {
  const _Language(this.arabic, this.change);
  final bool arabic;
  final VoidCallback change;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: change,
    icon: const Icon(Icons.language, size: 15, color: muted),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      side: const BorderSide(color: line),
      shape: const StadiumBorder(),
    ),
    label: Text(arabic ? 'English' : 'العربية', style: type(12)),
  );
}

class OnboardingArt extends StatelessWidget {
  const OnboardingArt(this.page, {required this.arabic, super.key});
  final bool arabic;
  final int page;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: pale,
      borderRadius: BorderRadius.circular(32),
    ),
    child: SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 362,
          height: 420,
          child: Stack(
            children: [
              Positioned(
                left: 71,
                top: 56,
                child: Container(
                  width: 220,
                  height: 220,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: ice,
                  ),
                  child: Container(
                    width: 160,
                    height: 160,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: blue,
                    ),
                    child: page == 0
                        ? CustomPaint(
                            size: const Size.square(60),
                            painter: _Stethoscope(),
                          )
                        : Icon(
                            page == 1
                                ? Icons.calendar_month_outlined
                                : Icons.check_circle_outline,
                            color: white,
                            size: 62,
                          ),
                  ),
                ),
              ),
              Positioned(
                right: 30,
                top: 40,
                child: Panel(
                  round: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: muted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        arabic ? 'عبدون، عمّان' : 'Abdoun, Amman',
                        style: strong(12, blue),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 22,
                top: 252,
                child: Panel(
                  round: 18,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Initials('Sara Haddad', size: 40),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            arabic ? 'د. سارة\nحداد' : 'Dr. Sara\nHaddad',
                            style: strong(13),
                          ),
                          Text(
                            arabic ? 'عيادة\nميدي بوك' : 'MediBook\nClinic',
                            style: note(12),
                          ),
                        ],
                      ),
                      const SizedBox(width: 34),
                      const Icon(Icons.star_rounded, color: blue, size: 17),
                      Text('4.9', style: strong(12)),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 22,
                top: 336,
                child: Panel(
                  round: 16,
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 14,
                  ),
                  child: Row(
                    children: [
                      const SymbolTile(Icons.check, side: 34),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            arabic ? 'تم الحجز' : 'Booked',
                            style: strong(12),
                          ),
                          Text(
                            arabic ? 'الثلاثاء ١٠:٣٠' : 'Tue, 10:30 AM',
                            style: note(11),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Stethoscope extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = white
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(11, 2)
        ..lineTo(11, 22)
        ..cubicTo(11, 43, 43, 43, 43, 22)
        ..lineTo(43, 2),
      p,
    );
    c.drawPath(
      Path()
        ..moveTo(27, 38)
        ..cubicTo(27, 60, 55, 57, 55, 45)
        ..lineTo(55, 37),
      p,
    );
    c.drawCircle(const Offset(55, 31), 6, p);
  }

  @override
  bool shouldRepaint(_Stethoscope old) => false;
}

enum _Mode { login, register, reset }

class Login extends StatefulWidget {
  const Login({super.key, this.service, this.arabic = false, this.onBack});
  final AuthService? service;
  final bool arabic;
  final VoidCallback? onBack;
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  var mode = _Mode.login;
  late var arabic = widget.arabic;
  bool busy = false;
  String? error;
  final hidden = <String, bool>{};
  final inputs = <String, String>{};
  final key = GlobalKey<FormState>();
  void show(_Mode next) => setState(() {
    mode = next;
    error = null;
    inputs.clear();
    hidden.clear();
    key.currentState?.reset();
  });
  String tr(String en, String ar) => arabic ? ar : en;
  Future<void> submit() async {
    if (busy || !key.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final service = widget.service ?? AuthService();
      final email = inputs['email']!.trim();
      switch (mode) {
        case _Mode.login:
          await service.login(email: email, password: inputs['password']!);
        case _Mode.register:
          await service.registerPatient(
            email: email,
            password: inputs['password']!,
            name: inputs['name']!,
            phoneNumber: inputs['phone']!,
          );
        case _Mode.reset:
          await service.sendPasswordResetEmail(email);
          if (!mounted) return;
          show(_Mode.login);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  'Check your inbox for a reset link.',
                  'راجع بريدك للحصول على رابط استعادة كلمة المرور.',
                ),
              ),
            ),
          );
      }
    } catch (e) {
      if (mounted) setState(() => error = errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String id, String caption, IconData icon, {String? hint}) {
    final password = id == 'password' || id == 'confirm';
    final obscure = hidden[id] ?? true;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption, style: type(13, weight: FontWeight.w500)),
          const SizedBox(height: 6),
          TextFormField(
            key: ValueKey((mode, id)),
            enabled: !busy,
            autocorrect: false,
            keyboardType: id == 'email'
                ? TextInputType.emailAddress
                : id == 'phone'
                ? TextInputType.phone
                : TextInputType.text,
            textInputAction: password && (!modeIsRegister || id == 'confirm')
                ? TextInputAction.done
                : TextInputAction.next,
            obscureText: password && obscure,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon, size: 18, color: muted),
              suffixIcon: !password
                  ? null
                  : IconButton(
                      tooltip: obscure
                          ? tr('Show password', 'إظهار كلمة المرور')
                          : tr('Hide password', 'إخفاء كلمة المرور'),
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                      ),
                      onPressed: () => setState(() => hidden[id] = !obscure),
                    ),
            ),
            onChanged: (v) => inputs[id] = v,
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) return tr('Required', 'مطلوب');
              if (id == 'email' &&
                  !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
                return tr('Enter a valid email', 'أدخل بريدًا صحيحًا');
              }
              if (id == 'phone' && !RegExp(r'^\+?\d{7,15}$').hasMatch(value)) {
                return tr('Enter 7 to 15 digits', 'أدخل من ٧ إلى ١٥ رقمًا');
              }
              if (id == 'password' && value.length < 6) {
                return tr(
                  'Use at least 6 characters',
                  'أدخل ستة أحرف على الأقل',
                );
              }
              if (id == 'confirm' && v != inputs['password']) {
                return tr(
                  'Passwords do not match',
                  'كلمتا المرور غير متطابقتين',
                );
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  bool get modeIsRegister => mode == _Mode.register;
  @override
  Widget build(BuildContext context) {
    final login = mode == _Mode.login, reset = mode == _Mode.reset;
    final title = login
        ? tr('Welcome back', 'أهلًا بعودتك')
        : reset
        ? tr('Forgot password?', 'نسيت كلمة المرور؟')
        : tr('Create account', 'إنشاء حساب');
    final back = login ? widget.onBack : () => show(_Mode.login);
    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final top = (58 - MediaQuery.paddingOf(context).top).clamp(
                16.0,
                58.0,
              );
              return SingleChildScrollView(
                child: Center(
                  child: Container(
                    width: 442,
                    padding: EdgeInsets.fromLTRB(20, top, 20, 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (box.maxHeight - top - 24).clamp(
                          0.0,
                          1500.0,
                        ),
                      ),
                      child: IntrinsicHeight(
                        child: Form(
                          key: key,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  if (back != null)
                                    RoundAction(
                                      Icons.chevron_left,
                                      'Back',
                                      back,
                                    ),
                                  if (modeIsRegister) ...[
                                    Expanded(
                                      child: Text(
                                        title,
                                        style: strong(18),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    const SizedBox(width: 44),
                                  ] else ...[
                                    const Spacer(),
                                    _Language(
                                      arabic,
                                      () => setState(() => arabic = !arabic),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 24),
                              if (login)
                                const Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: CalendarMark(),
                                ),
                              if (reset)
                                const Center(
                                  child: CircleAvatar(
                                    radius: 52,
                                    backgroundColor: pale,
                                    child: CircleAvatar(
                                      radius: 36,
                                      backgroundColor: blue,
                                      child: Icon(
                                        Icons.lock_outline,
                                        color: white,
                                        size: 30,
                                      ),
                                    ),
                                  ),
                                ),
                              if (!modeIsRegister) gap,
                              if (!modeIsRegister)
                                Text(
                                  title,
                                  style: bold(26),
                                  textAlign: login
                                      ? TextAlign.start
                                      : TextAlign.center,
                                ),
                              if (!modeIsRegister) smallGap,
                              Text(
                                login
                                    ? tr(
                                        'Sign in to manage your appointments.',
                                        'سجّل الدخول لإدارة مواعيدك.',
                                      )
                                    : reset
                                    ? tr(
                                        'Enter your account email to request a reset link.',
                                        'أدخل بريد حسابك لاستلام رابط الاستعادة.',
                                      )
                                    : tr(
                                        'Join MediBook to book and track your visits at our clinic.',
                                        'انضم إلى ميدي بوك لحجز الزيارات ومتابعتها.',
                                      ),
                                style: note(14),
                                textAlign: reset
                                    ? TextAlign.center
                                    : TextAlign.start,
                              ),
                              if (modeIsRegister) ...[
                                field(
                                  'name',
                                  tr('Full name', 'الاسم الكامل'),
                                  Icons.person_outline,
                                ),
                              ],
                              field(
                                'email',
                                tr('Email address', 'البريد الإلكتروني'),
                                Icons.mail_outline,
                                hint: 'you@example.com',
                              ),
                              if (modeIsRegister)
                                field(
                                  'phone',
                                  tr('Phone number', 'رقم الهاتف'),
                                  Icons.phone_outlined,
                                ),
                              if (!reset)
                                field(
                                  'password',
                                  tr('Password', 'كلمة المرور'),
                                  Icons.lock_outline,
                                ),
                              if (modeIsRegister)
                                field(
                                  'confirm',
                                  tr('Confirm password', 'تأكيد كلمة المرور'),
                                  Icons.lock_outline,
                                ),
                              if (login) ...[
                                smallGap,
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => show(_Mode.reset),
                                    child: Text(
                                      tr(
                                        'Forgot password?',
                                        'نسيت كلمة المرور؟',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (error != null)
                                Text(
                                  error!,
                                  style: note(13, const Color(0xffb91c1c)),
                                ),
                              gap,
                              BlueButton(
                                busy
                                    ? tr('Please wait…', 'يرجى الانتظار…')
                                    : login
                                    ? tr('Sign in', 'تسجيل الدخول')
                                    : reset
                                    ? tr(
                                        'Send reset link',
                                        'إرسال رابط الاستعادة',
                                      )
                                    : title,
                                busy ? null : submit,
                              ),
                              if (login) ...[
                                const SizedBox(height: 24),
                                Text(
                                  tr(
                                    'Use your clinic account to access the doctor or admin portal.',
                                    'استخدم حساب العيادة لدخول الطبيب أو مدير النظام.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: note(),
                                ),
                              ],
                              const Spacer(),
                              gap,
                              Center(
                                child: Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (!reset)
                                      Text(
                                        login
                                            ? tr(
                                                'Don’t have an account?',
                                                'ليس لديك حساب؟',
                                              )
                                            : tr(
                                                'Already have an account?',
                                                'لديك حساب؟',
                                              ),
                                        style: note(14),
                                      ),
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => show(
                                              login
                                                  ? _Mode.register
                                                  : _Mode.login,
                                            ),
                                      child: Text(
                                        login
                                            ? tr('Sign up', 'إنشاء حساب')
                                            : tr(
                                                'Back to sign in',
                                                'العودة لتسجيل الدخول',
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
