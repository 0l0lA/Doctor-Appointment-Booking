import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'models/models.dart';
import 'services/account_service.dart';
import 'services/admin_service.dart';
import 'services/appointment_service.dart';
import 'services/auth_service.dart';
import 'services/doctor_service.dart';
import 'services/error_messages.dart';
import 'services/slot_service.dart';
import 'editor.dart';

class Clinic extends StatefulWidget {
  const Clinic({super.key, required this.user});
  final UserModel user;
  @override
  State<Clinic> createState() => _ClinicState();
}

class _ClinicState extends State<Clinic> {
  UserModel get user => widget.user;
  final slots = SlotService();
  final appointments = AppointmentService();
  final accounts = AccountService();
  late final users = AdminService().watchUsers();
  late final bookings = user.isDoctor
      ? appointments.watchDoctorAppointments(user.id)
      : appointments.watchPatientAppointments(user.id);
  late var doctors = slots.directory();
  String when(DateTime date) => date.toString().substring(0, 16);
  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted && user.isPatient) {
        setState(() => doctors = slots.directory());
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage(e))));
      }
    }
  }

  Future<void> edit(
    String label,
    Map<String, String> fields,
    Future<void> Function(Map<String, String>) save,
  ) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(label),
        content: SizedBox(
          width: 380,
          child: Editor(
            label: label,
            fields: fields,
            save: (values) async {
              await save(values);
              if (dialog.mounted) Navigator.pop(dialog);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }

  Future<void> doctorForm([UserModel? doctor]) async {
    final info = doctor == null
        ? null
        : await DoctorService().getDoctor(doctor.id);
    await edit(
      doctor == null ? 'Add doctor' : 'Edit doctor',
      {
        'Name': doctor?.name ?? '',
        'Phone': doctor?.phoneNumber ?? '',
        'Bio': info?.bio ?? '',
        if (doctor == null) ...{
          'Email': '',
          'Password': '',
          'Confirm password': '',
        },
      },
      (v) async {
        if (doctor == null) {
          await accounts.addDoctor(
            name: v['Name']!,
            email: v['Email']!,
            password: v['Password']!,
            phone: v['Phone']!,
            bio: v['Bio']!,
            adminId: user.id,
          );
        } else {
          await accounts.editDoctor(
            doctor.id,
            name: v['Name']!,
            phone: v['Phone']!,
            bio: v['Bio']!,
          );
        }
      },
    );
  }

  Widget list<T>(
    Stream<List<T>> stream,
    Widget Function(T) item,
  ) => StreamBuilder<List<T>>(
    stream: stream,
    builder: (context, s) {
      if (s.hasError) return Center(child: Text(errorMessage(s.error!)));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) return const Center(child: Text('No records yet'));
      return ListView.builder(
        itemCount: s.data!.length,
        itemBuilder: (_, i) => item(s.data![i]),
      );
    },
  );

  Widget panel(String title, String subtitle, List<Widget> actions) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          Text(subtitle),
          Wrap(spacing: 6, children: actions),
        ],
      ),
    ),
  );
  Widget button(String text, Future<void> Function() action) =>
      TextButton(onPressed: () => run(action), child: Text(text));

  Widget account(UserModel u) =>
      panel(u.name, '${u.role.name} · ${u.status.name} · ${u.email}', [
        if (!u.isAdmin)
          button(
            u.isActive ? 'Deactivate' : 'Activate',
            () => accounts.setActive(u.id, !u.isActive),
          ),
        if (u.isDoctor) ...[
          button('Edit', () => doctorForm(u)),
          button(
            'Remove',
            () => edit(
              'Remove ${u.name} and disable account?',
              {},
              (_) => accounts.removeDoctor(u.id),
            ),
          ),
        ],
      ]);

  Future<void> choose(
    String doctor, {
    AppointmentModel? previous,
    DateTime? first,
  }) async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime((first ?? today).year + 2),
      initialDate: first == null || first.isBefore(today) ? today : first,
    );
    if (date == null) return;
    final times = await slots.onDay(doctor, date);
    if (!mounted) return;
    final time = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(times.isEmpty ? 'No free times' : 'Choose a time'),
        children: [
          for (final t in times)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, t),
              child: Text(t),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back'),
          ),
        ],
      ),
    );
    if (time == null) return;
    await edit(
      '${previous == null ? "Book" : "Reschedule"} ${date.toString().substring(0, 10)} $time',
      {if (previous == null) 'Reason': ''},
      (v) async {
        if (previous == null) {
          await appointments.bookAppointment(
            patientId: user.id,
            doctorId: doctor,
            date: date,
            time: time,
            reason: v['Reason']!,
          );
        } else {
          await appointments.rescheduleAppointment(
            appointmentId: previous.id,
            newDate: date,
            newTime: time,
          );
        }
      },
    );
  }

  Widget directory() => FutureBuilder<List<(ClinicDoctor, DateTime?)>>(
    future: doctors,
    builder: (context, s) {
      if (s.hasError) return Center(child: Text(errorMessage(s.error!)));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) {
        return const Center(child: Text('No doctors available'));
      }
      return ListView(
        children: [
          for (final (d, next) in s.data!)
            panel(
              d.name,
              next == null
                  ? 'No working hours'
                  : 'Next available · ${when(next)}',
              [
                if (next != null)
                  button('Book', () => choose(d.id, first: next)),
              ],
            ),
        ],
      );
    },
  );

  Future<void> history(String patient) async {
    final visits = await appointments.visits(patient);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Past visits'),
        scrollable: true,
        content: Column(
          children: [
            if (visits.isEmpty) const Text('No past visits'),
            for (final v in visits)
              Text(
                '${v.visitDate.toString().substring(0, 10)} ${v.visitTime}\n${v.reason}\n${v.doctorNotes}\n',
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget appointment(AppointmentModel a) {
    final id = user.isDoctor ? a.patientId : a.doctorId;
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(id).get(),
      builder: (context, s) => panel(
        '${s.data?.data()?["name"] ?? "…"} · ${a.status.name}',
        '${when(a.dateTime)} · ${a.reason}',
        [
          if (user.isDoctor) ...[
            button('Past visits', () => history(a.patientId)),
            if (a.status == AppointmentStatus.pending) ...[
              button(
                'Accept',
                () => appointments.updateStatus(
                  a.id,
                  AppointmentStatus.confirmed,
                ),
              ),
              button(
                'Reject',
                () =>
                    appointments.updateStatus(a.id, AppointmentStatus.rejected),
              ),
            ],
            if (a.status == AppointmentStatus.confirmed &&
                !a.dateTime.isAfter(DateTime.now()))
              button(
                'Complete visit',
                () => edit(
                  'Save visit',
                  {'Doctor notes': ''},
                  (v) => appointments.updateStatus(
                    a.id,
                    AppointmentStatus.completed,
                    doctorNotes: v['Doctor notes'],
                  ),
                ),
              ),
          ],
          if (a.canBeChanged) ...[
            if (user.isPatient)
              button('Reschedule', () => choose(a.doctorId, previous: a)),
            button(
              'Cancel',
              () => edit(
                'Cancel appointment?',
                {},
                (_) => appointments.cancelAppointment(a.id),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: user.isPatient ? 2 : 1,
    child: Scaffold(
      appBar: AppBar(
        title: Text('MediBook · ${user.name}'),
        actions: [
          if (user.isPatient)
            IconButton(
              onPressed: () => setState(() => doctors = slots.directory()),
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh doctors',
            ),
          IconButton(
            onPressed: AuthService().logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
          ),
        ],
        bottom: TabBar(
          tabs: [
            if (user.isPatient) const Tab(text: 'Doctors'),
            Tab(text: user.isAdmin ? 'Accounts' : 'Appointments'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          if (user.isPatient) directory(),
          if (user.isAdmin)
            Column(
              children: [
                button('Add doctor', () => doctorForm()),
                Expanded(child: list(users, account)),
              ],
            )
          else
            list(bookings, appointment),
        ],
      ),
    ),
  );
}
