import 'design.dart';
import 'services/availability_service.dart';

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
  const Clinic({super.key, this.firestore, required this.user});
  final UserModel user;
  final FirebaseFirestore? firestore;
  @override
  State<Clinic> createState() => _ClinicState();
}

class _ClinicState extends State<Clinic> {
  UserModel get user => widget.user;

  late final db = widget.firestore ?? FirebaseFirestore.instance;
  late final slots = SlotService(firestore: db);
  late final appointments = AppointmentService(firestore: db);
  late final accounts = AccountService(firestore: db);
  late final availability = AvailabilityService(firestore: db);
  late final admin = AdminService(firestore: db);
  late final patients = admin.watchUsers(role: UserRole.patient);
  late final staff = admin.watchUsers(role: UserRole.doctor);
  late final allVisits = admin.watchAllAppointments();
  late final hours = availability.watchAvailability(user.id);
  late final requests = bookings.map(
    (items) =>
        items.where((a) => a.status == AppointmentStatus.pending).toList(),
  );
  late final schedule = bookings.map(
    (items) =>
        items.where((a) => a.status != AppointmentStatus.pending).toList(),
  );
  int index = 0;
  late final bookings = user.isDoctor
      ? appointments.watchDoctorAppointments(user.id)
      : appointments.watchPatientAppointments(user.id);
  late var doctors = slots.directory();
  String when(DateTime date) => date.toString().substring(0, 16);
  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted && user.isPatient && index == 1) {
        setState(() {
          doctors = slots.directory();
        });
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
        : await DoctorService(firestore: db).getDoctor(doctor.id);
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

  Widget panel(String title, String subtitle, List<Widget> actions) =>
      ClinicCard(title, subtitle, actions);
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
    required String name,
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
      '${previous == null ? "Book" : "Reschedule"} with $name · ${date.toString().substring(0, 10)} $time',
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
                button('View profile', () async {
                  final book = await detail('Doctor profile', d.name, [
                    if (d.bio.isNotEmpty) d.bio,
                    '${d.experienceYears} years of experience',
                    'Consultation fee: ${d.fee.toStringAsFixed(2)}',
                    if (d.phoneNumber.isNotEmpty) d.phoneNumber,
                    if (next != null) 'Next available: ${when(next)}',
                  ], next == null ? null : 'Book appointment');
                  if (book && mounted) {
                    await choose(d.id, name: d.name, first: next);
                  }
                }),
                if (next != null)
                  button('Book', () => choose(d.id, name: d.name, first: next)),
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
      future: db.collection('users').doc(id).get(),
      builder: (context, s) => panel(
        '${s.data?.data()?["name"] ?? (s.connectionState == ConnectionState.waiting ? "…" : "Unavailable")} · ${a.status.name}',
        '${when(a.dateTime)} · ${a.reason}',
        [
          button('Details', () async {
            final patient = user.isAdmin
                ? await db.collection('users').doc(a.patientId).get()
                : null;
            if (!mounted) return;
            await detail('Appointment details', when(a.dateTime), [
              if (patient != null)
                'Patient: ${patient.data()?['name'] ?? 'Unavailable'}',
              '${user.isDoctor ? 'Patient' : 'Doctor'}: ${s.data?.data()?['name'] ?? 'Unavailable'}',
              'Status: ${a.status.name}',
              if (a.reason.isNotEmpty) 'Reason: ${a.reason}',
            ], null);
          }),
          if (user.isDoctor) ...[
            if (s.hasData)
              button('Patient info', () async {
                final data = s.data!.data();
                await detail('Patient info', data?['name'] ?? 'Unavailable', [
                  data?['phoneNumber'] ?? '',
                  data?['email'] ?? '',
                ], null);
              }),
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
              button(
                'Reschedule',
                () => choose(
                  a.doctorId,
                  name: s.data?.data()?['name'] ?? 'Doctor',
                  previous: a,
                ),
              ),
            button(
              'Cancel',
              () => edit(
                'Cancel appointment on ${when(a.dateTime)}?',
                {},
                (_) => appointments.cancelAppointment(a.id),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<bool> detail(
    String title,
    String heading,
    List<String> lines,
    String? action,
  ) async {
    return await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            settings: RouteSettings(
              name:
                  '/${user.role.name}/${title.toLowerCase().replaceAll(' ', '-')}',
            ),
            builder: (page) => Scaffold(
              appBar: AppBar(title: Text(title)),
              body: SafeArea(
                child: ListView(
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: ClinicCard(heading, lines.join('\n\n'), [
                          if (action != null)
                            FilledButton(
                              onPressed: () => Navigator.pop(page, true),
                              child: Text(action),
                            ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ) ??
        false;
  }

  Future<void> period([AvailabilityModel? old]) async {
    final day = await showDialog<int>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Choose weekday'),
        children: [
          for (final (i, label) in AvailabilityModel.dayNames.indexed)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, i + 1),
              child: Text(label),
            ),
        ],
      ),
    );
    if (day == null || !mounted) return;
    await edit(
      'Save ${AvailabilityModel.dayNames[day - 1]} hours',
      {
        'Start (HH:mm)': old?.startTime ?? '09:00',
        'End (HH:mm)': old?.endTime ?? '17:00',
      },
      (v) async {
        final week = await availability.getAvailability(user.id);
        week.removeWhere((p) => p.id == old?.id);
        week.add(
          AvailabilityModel(
            id: old?.id ?? '',
            doctorId: user.id,
            dayOfWeek: day,
            startTime: v['Start (HH:mm)']!,
            endTime: v['End (HH:mm)']!,
            isActive: old?.isActive ?? true,
          ),
        );
        await availability.saveWeek(user.id, week);
      },
    );
  }

  Widget workingHours() => Column(
    children: [
      button('Add working hours', () => period()),
      Expanded(
        child: list(
          hours,
          (p) => panel(
            p.dayName,
            '${p.startTime} – ${p.endTime}${p.isActive ? '' : ' (inactive)'}',
            [
              button('Edit', () => period(p)),
              button(
                'Remove',
                () =>
                    edit('Remove ${p.dayName} ${p.startTime}?', {}, (_) async {
                      final week = await availability.getAvailability(user.id);
                      week.removeWhere((item) => item.id == p.id);
                      await availability.saveWeek(user.id, week);
                    }),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget dashboard() {
    if (user.isAdmin) {
      return FutureBuilder<DashboardStats>(
        future: admin.getDashboardStats(),
        builder: (_, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(errorMessage(snapshot.error!)));
          }
          final stats = snapshot.data;
          if (stats == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return overview('${stats.appointmentsToday} appointments today', [
            '${stats.patients} patients',
            '${stats.activeDoctors} active doctors',
            '${stats.appointments} total bookings · ${stats.pending} pending',
            '${stats.confirmed} confirmed · ${stats.completed} completed',
            '${stats.cancelled} cancelled or rejected',
          ]);
        },
      );
    }
    return StreamBuilder<List<AppointmentModel>>(
      stream: bookings,
      builder: (_, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text(errorMessage(snapshot.error!)));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final upcoming = snapshot.data!.where((a) => a.isUpcoming).toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
        final pending = snapshot.data!
            .where((a) => a.status == AppointmentStatus.pending)
            .length;
        return overview(
          upcoming.isEmpty
              ? 'No upcoming visits'
              : 'Next visit · ${when(upcoming.first.dateTime)}',
          [
            if (upcoming.isNotEmpty) 'Status: ${upcoming.first.status.name}',
            '${upcoming.length} upcoming · $pending pending',
          ],
        );
      },
    );
  }

  List<(String, IconData)> get pages => [
    ('Home', Icons.home_outlined),
    if (user.isPatient) ...[
      ('Doctors', Icons.groups_outlined),
      ('My visits', Icons.event_note),
    ] else if (user.isDoctor) ...[
      ('Requests', Icons.inbox_outlined),
      ('Schedule', Icons.date_range),
      ('Hours', Icons.access_time),
    ] else ...[
      ('Patients', Icons.people_outline),
      ('Doctors', Icons.medical_services_outlined),
      ('Bookings', Icons.event_note),
    ],
  ];
  void select(int i) => setState(() {
    index = i;
    if (user.isPatient && i == 1) doctors = slots.directory();
  });
  Widget overview(String title, List<String> lines) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 12),
    children: [
      Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hello, ${user.name}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            for (final line in lines) Text(line),
          ],
        ),
      ),
      for (final (i, page) in pages.indexed.skip(1))
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          child: ListTile(
            leading: Icon(page.$2),
            title: Text(page.$1),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => select(i),
          ),
        ),
    ],
  );

  Widget content() => switch (pages[index].$1) {
    'Doctors' when user.isPatient => directory(),
    'My visits' => list(bookings, appointment),
    'Requests' => list(requests, appointment),
    'Schedule' => list(schedule, appointment),
    'Hours' => workingHours(),
    'Patients' => list(patients, account),
    'Doctors' => Column(
      children: [
        button('Add doctor', () => doctorForm()),
        Expanded(child: list(staff, account)),
      ],
    ),
    'Bookings' => list(allVisits, appointment),
    _ => dashboard(),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (popped, result) {
        if (!popped) select(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(index == 0 ? 'MediBook' : pages[index].$1),
          actions: [
            if (user.isPatient && index == 1)
              IconButton(
                onPressed: () => select(1),
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh doctors',
              ),
            IconButton(
              onPressed: () => AuthService().logout(),
              icon: const Icon(Icons.logout),
              tooltip: 'Sign out',
            ),
          ],
        ),
        body: SafeArea(
          child: Row(
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: select,
                  extended: true,
                  destinations: [
                    for (final page in pages)
                      NavigationRailDestination(
                        icon: Icon(page.$2),
                        label: Text(page.$1),
                      ),
                  ],
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: KeyedSubtree(key: ValueKey(index), child: content()),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: index,
                onDestinationSelected: select,
                labelBehavior:
                    NavigationDestinationLabelBehavior.onlyShowSelected,
                destinations: [
                  for (final page in pages)
                    NavigationDestination(icon: Icon(page.$2), label: page.$1),
                ],
              ),
      ),
    );
  }
}
