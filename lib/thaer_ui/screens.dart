import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/account_service.dart';
import '../services/admin_service.dart';
import '../services/appointment_service.dart';
import '../services/auth_service.dart';
import '../services/availability_service.dart';
import '../services/doctor_service.dart';
import '../services/error_messages.dart';
import '../services/slot_service.dart';
import 'design.dart';

/// Role navigation and presentation for the optional Stage 2 UI.
/// All mutations are delegated to the existing team services.
class Clinic extends StatefulWidget {
  const Clinic({
    required this.user,
    this.firestore,
    this.onLogout,
    this.accountService,
    super.key,
  });
  final UserModel user;
  final FirebaseFirestore? firestore;
  final VoidCallback? onLogout;
  final AccountService? accountService;
  @override
  State<Clinic> createState() => _ClinicState();
}

class _ClinicState extends State<Clinic> {
  UserModel get user => widget.user;
  late final db = widget.firestore ?? FirebaseFirestore.instance;
  late final slots = SlotService(firestore: db);
  late final appointments = AppointmentService(firestore: db);
  late final accounts = widget.accountService ?? AccountService(firestore: db);
  late final availability = AvailabilityService(firestore: db);
  late final admin = AdminService(firestore: db);
  late final patients = admin.watchUsers(role: UserRole.patient);
  late final staff = admin.watchUsers(role: UserRole.doctor);
  late final allVisits = admin.watchAllAppointments();
  late Stream<List<AvailabilityModel>> hours;
  late final requests = bookings.map(
    (items) =>
        items.where((a) => a.status == AppointmentStatus.pending).toList(),
  );
  late final schedule = bookings.map(
    (items) =>
        items.where((a) => a.status != AppointmentStatus.pending).toList(),
  );
  int index = 0;
  final search = TextEditingController();
  final results = ScrollController();
  String? receipt;
  bool todayOnly = false;

  @override
  void dispose() {
    search.dispose();
    results.dispose();
    super.dispose();
  }

  late final bookings = user.isDoctor
      ? appointments.watchDoctorAppointments(user.id)
      : appointments.watchPatientAppointments(user.id);
  late var doctors = slots.directory();

  String when(DateTime value) =>
      value.toIso8601String().substring(0, 16).replaceFirst('T', ' ');

  Widget button(String caption, Future<void> Function() action) => TextButton(
    child: Text(caption),
    onPressed: () async {
      FocusManager.instance.primaryFocus?.unfocus();
      try {
        await action();
      } catch (error) {
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
        }
      }
    },
  );

  Future<void> edit(
    String title,
    Map<String, String> fields,
    Future<void> Function(Map<String, String>) save, {
    String? confirmLabel,
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) {
        void dismiss() => Navigator.of(dialog).pop();
        return AlertDialog(
          title: Text(title),
          scrollable: true,
          actions: [TextButton(onPressed: dismiss, child: const Text('Back'))],
          content: SizedBox(
            width: 380,
            child: ClinicForm(
              label: confirmLabel ?? title,
              fields: fields,
              save: (input) async {
                await save(input);
                if (dialog.mounted) dismiss();
              },
            ),
          ),
        );
      },
    );
  }

  Widget list<T>(
    Stream<List<T>> source,
    Widget Function(T) render, {
    bool Function(T)? visible,
  }) {
    return StreamBuilder<List<T>>(
      stream: source,
      builder: (_, data) {
        final items = visible == null
            ? data.data
            : data.data?.where(visible).toList();
        if (data.hasError) {
          return Center(child: Text(errorMessage(data.error!)));
        }
        if (items == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (items.isEmpty) return const Center(child: Text('No records yet'));
        return ListView.builder(
          itemBuilder: (_, index) => render(items[index]),
          itemCount: items.length,
        );
      },
    );
  }

  Widget account(UserModel person) {
    final active = person.isActive;
    return ClinicCard(
      person.name,
      '${person.role.name} · ${person.status.name} · ${person.email}',
      [
        if (!person.isAdmin)
          button(
            active ? 'Deactivate' : 'Activate',
            () => accounts.setActive(person.id, !active),
          ),
        if (person.isDoctor) ...[
          button('Edit', () => doctorForm(person)),
          button(
            'Remove',
            () => edit(
              'Remove ${person.name} and disable account?',
              {},
              (_) => accounts.removeDoctor(person.id),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> doctorForm([UserModel? person]) async {
    final adding = person == null;
    final profile = adding
        ? null
        : await DoctorService(firestore: db).getDoctor(person.id);
    await edit(
      adding ? 'Add doctor' : 'Edit doctor',
      {
        'Name': person?.name ?? '',
        'Phone': person?.phoneNumber ?? '',
        'Bio': profile?.bio ?? '',
        if (adding) ...{'Email': '', 'Password': '', 'Confirm password': ''},
      },
      (input) async {
        final name = input['Name']!,
            phone = input['Phone']!,
            bio = input['Bio']!;
        if (person != null) {
          await accounts.editDoctor(
            person.id,
            name: name,
            phone: phone,
            bio: bio,
          );
        } else {
          await accounts.addDoctor(
            name: name,
            phone: phone,
            bio: bio,
            adminId: user.id,
            email: input['Email']!,
            password: input['Password']!,
          );
        }
      },
    );
  }

  Future<void> choose(
    String doctor, {
    required String name,
    AppointmentModel? previous,
    DateTime? first,
  }) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = first != null && first.isAfter(today) ? first : today;
    final day = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: today,
      lastDate: DateTime(start.year + 2),
    );
    if (day == null) return;
    final open = await slots.onDay(doctor, day);
    if (!mounted) return;
    final time = await showDialog<String>(
      context: context,
      builder: (picker) {
        Widget option(String label, [String? result]) => SimpleDialogOption(
          child: Text(label),
          onPressed: () => Navigator.of(picker).pop(result),
        );
        return SimpleDialog(
          title: Text(open.isEmpty ? 'No free times' : 'Choose a time'),
          children: [
            for (final value in open) option(value, value),
            option('Back'),
          ],
        );
      },
    );
    if (time == null || !mounted) return;
    final verb = previous == null ? 'Book' : 'Reschedule';
    final date = day.toIso8601String().split('T').first;
    await edit(
      '$verb with $name · $date $time',
      {if (previous == null) 'Reason': ''},
      (values) async {
        if (previous != null) {
          await appointments.rescheduleAppointment(
            appointmentId: previous.id,
            newDate: day,
            newTime: time,
          );
          return;
        }
        await appointments.bookAppointment(
          patientId: user.id,
          doctorId: doctor,
          date: day,
          time: time,
          reason: values['Reason']!,
        );
        if (mounted && index == 1) {
          setState(() {
            receipt = '$name · $date $time';
            doctors = slots.directory();
          });
          if (results.hasClients) results.jumpTo(0);
        }
      },
      confirmLabel: previous == null ? 'Confirm booking' : 'Confirm new time',
    );
  }

  Widget directory() => FutureBuilder<List<(ClinicDoctor, DateTime?)>>(
    future: doctors,
    builder: (_, result) {
      final entries = result.data;
      if (result.hasError) {
        return Center(child: Text(errorMessage(result.error!)));
      }
      if (entries == null) {
        return const Center(child: CircularProgressIndicator());
      }
      if (entries.isEmpty) {
        return const Center(child: Text('No doctors available'));
      }
      final query = search.text.trim().toLowerCase();
      final matches = entries.where((entry) {
        final doctor = entry.$1;
        return doctor.name.toLowerCase().contains(query) ||
            doctor.bio.toLowerCase().contains(query);
      }).toList();
      return ListView(
        controller: results,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: search,
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Search doctors',
                hintText: 'Name or specialty',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(search.clear),
                      ),
              ),
              onChanged: (_) => setState(() {
                receipt = null;
              }),
            ),
          ),
          if (receipt != null)
            ClinicCard('Request sent · pending', receipt!, [
              TextButton.icon(
                onPressed: () => select(2),
                icon: const Icon(Icons.event_available),
                label: const Text('View appointments'),
              ),
            ]),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No matching doctors')),
            ),
          for (final (d, next) in matches)
            ClinicCard(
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

  Future<void> history(String id) async {
    final past = await appointments.visits(id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (page) => AlertDialog(
        title: const Text('Past visits'),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (past.isEmpty) const Text('No past visits'),
            for (final record in past)
              ListTile(
                title: Text(
                  '${record.visitDate.toIso8601String().split('T').first} ${record.visitTime}',
                ),
                subtitle: Text('${record.reason}\n${record.doctorNotes}'),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(page).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget appointment(AppointmentModel a) {
    final contactId = user.isDoctor ? a.patientId : a.doctorId;
    final contact = db.collection('users').doc(contactId);
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: contact.get(),
      builder: (context, s) {
        final person = s.data?.data();
        final String display =
            person?['name'] ??
            (s.connectionState == ConnectionState.waiting
                ? '…'
                : 'Unavailable');
        return ClinicCard(
          '$display · ${a.status.name}',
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
              if (a.status == AppointmentStatus.pending)
                for (final choice in [
                  ('Accept', AppointmentStatus.confirmed),
                  ('Reject', AppointmentStatus.rejected),
                ])
                  button(
                    choice.$1,
                    () => appointments.updateStatus(a.id, choice.$2),
                  ),
              if (a.status == AppointmentStatus.confirmed &&
                  !a.dateTime.isAfter(DateTime.now()))
                button(
                  'Complete visit',
                  () => edit(
                    'Save visit',
                    {'Doctor notes': ''},
                    (notes) => appointments.updateStatus(
                      a.id,
                      AppointmentStatus.completed,
                      doctorNotes: notes['Doctor notes'],
                    ),
                  ),
                ),
            ],
            if (a.canBeChanged && user.isPatient)
              button(
                'Reschedule',
                () => choose(
                  a.doctorId,
                  name: display,
                  first: a.dateTime,
                  previous: a,
                ),
              ),
            if (a.canBeChanged)
              button(
                'Cancel',
                () => edit(
                  'Cancel appointment on ${when(a.dateTime)}?',
                  {},
                  (_) => appointments.cancelAppointment(a.id),
                  confirmLabel: 'Confirm cancellation',
                ),
              ),
          ],
        );
      },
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
                      child: SizedBox(
                        width: 680,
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
        if (old != null && mounted) await showSavedHours(old.id);
      },
    );
  }

  // Display the stored time, since an edit replaces the weekly schedule.
  Future<void> showSavedHours(String id) async {
    String message = 'Hours submitted. Reopen Hours to check the saved time.';
    try {
      final saved = await db.collection('availability').doc(id).get();
      final data = saved.data();
      if (data != null && data['doctorId'] == user.id) {
        final period = AvailabilityModel.fromMap(id, data);
        message =
            'Saved ${period.dayName} · ${period.startTime} – ${period.endTime}';
      }
    } on FirebaseException {
      // A failed read after a successful save should not prompt a second write.
    }
    if (!mounted) return;
    setState(() => hours = availability.watchAvailability(user.id));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget workingHours() => Column(
    children: [
      button('Add working hours', () => period()),
      Expanded(
        child: list(
          hours,
          (p) => ClinicCard(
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
          String count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';
          return overview(
            "${count(stats.appointmentsToday, 'appointment')} today",
            [
              count(stats.patients, 'patient'),
              count(stats.activeDoctors, 'active doctor'),
              "${count(stats.appointments, 'total booking')} · ${stats.pending} pending",
              '${stats.confirmed} confirmed · ${stats.completed} completed',
              '${stats.cancelled} cancelled or rejected',
            ],
            stats: stats,
          );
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
    if (i != index) {
      search.clear();
      receipt = null;
      todayOnly = false;
    }
    index = i;
    if (user.isPatient && i == 1) doctors = slots.directory();
    if (user.isDoctor && pages[i].$1 == 'Hours') {
      hours = availability.watchAvailability(user.id);
    }
  });
  Widget overview(
    String title,
    List<String> lines, {
    DashboardStats? stats,
  }) => ListView(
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
      if (stats != null)
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          child: ListTile(
            leading: const Icon(Icons.bar_chart),
            title: const Text('Statistics'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => detail(
              'Statistics',
              'Bookings created in the last 7 days',
              [
                for (final day in stats.lastSevenDays.entries)
                  '${when(day.key).split(' ').first}   ·   ${day.value}',
                'Cancelled or rejected: ${(100 * stats.cancellationRate).toStringAsFixed(1)}% of all bookings',
                'Doctors: ${stats.doctors} · Admins: ${stats.admins}',
                'Disabled accounts: ${stats.disabledUsers}',
              ],
              null,
            ),
          ),
        ),
    ],
  );

  Widget content() => switch (pages[index].$1) {
    'Doctors' when user.isPatient => directory(),
    'My visits' => list(bookings, appointment),
    'Requests' => list(requests, appointment),
    'Schedule' => Column(
      children: [
        FilterChip(
          label: const Text('Today only'),
          selected: todayOnly,
          onSelected: (value) => setState(() => todayOnly = value),
        ),
        Expanded(
          child: list<AppointmentModel>(
            schedule,
            appointment,
            visible: todayOnly
                ? (a) => DateUtils.isSameDay(a.dateTime, DateTime.now())
                : null,
          ),
        ),
      ],
    ),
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
              onPressed: widget.onLogout ?? () => AuthService().logout(),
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
