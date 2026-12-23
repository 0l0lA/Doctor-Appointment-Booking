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

part 'dashboard.dart';
part 'booking.dart';
part 'patient.dart';
part 'records.dart';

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

  Future<void> perform(Future<void> Function() action) async {
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage(error))));
      }
    }
  }

  Widget button(String caption, Future<void> Function() action) {
    final dangerAction = const {
      'Reject',
      'Cancel',
      'Remove',
      'Deactivate',
    }.contains(caption);
    final primaryAction = const {
      'Accept',
      'Reschedule',
      'Complete visit',
      'Book',
    }.contains(caption);
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: dangerAction ? const Color(0xffb91c1c) : blueText,
        backgroundColor: primaryAction ? pale : null,
        side: dangerAction ? const BorderSide(color: Color(0xfffca5a5)) : null,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      onPressed: () => perform(action),
      child: Text(caption),
    );
  }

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
    return Panel(
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: _stack([
        Row(
          children: [
            Initials(person.name),
            _space,
            Expanded(
              child: _stack([
                Text(person.name, style: strong(14)),
                Text(person.email, style: note(12)),
              ]),
            ),
            Status(person.status.name),
          ],
        ),
        smallGap,
        Wrap(
          spacing: 6,
          children: [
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
        ),
      ]),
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
    final title = previous == null ? 'Book appointment' : 'Reschedule';
    final day = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(builder: (_) => _ChooseDay(title, name, start, today)),
    );
    if (day == null || !mounted) return;
    final open = await slots.onDay(doctor, day);
    if (!mounted) return;
    final time = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _ChooseTime(name, day, open, (time, reason) async {
          if (previous != null) {
            await appointments.rescheduleAppointment(
              appointmentId: previous.id,
              newDate: day,
              newTime: time,
            );
          } else {
            await appointments.bookAppointment(
              patientId: user.id,
              doctorId: doctor,
              date: day,
              time: time,
              reason: reason,
            );
          }
        }, reschedule: previous != null),
      ),
    );
    if (time == null || !mounted || index != 1) return;
    final date = day.toIso8601String().split('T').first;
    setState(() {
      receipt = '$name · $date $time';
      doctors = slots.directory();
    });
    if (results.hasClients) results.jumpTo(0);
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
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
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
          if (matches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: Text(
                "${matches.length} ${matches.length == 1 ? 'doctor' : 'doctors'}",
                style: strong(15),
              ),
            ),
          for (final (d, next) in matches) doctorCard(d, next),
        ],
      );
    },
  );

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
        return Panel(
          margin: const EdgeInsets.fromLTRB(20, 6, 20, 8),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 9),
          child: _stack([
            Row(
              children: [
                Initials(display, size: 50),
                _space,
                Expanded(
                  child: _stack([
                    Text(display, style: strong(15)),
                    Text(
                      user.isDoctor ? 'Patient' : 'MediBook Clinic',
                      style: note(12),
                    ),
                  ]),
                ),
                Status(a.status.name),
              ],
            ),
            const SizedBox(height: 12),
            _dateStrip(context, a),
            if (a.reason.isNotEmpty) ...[
              smallGap,
              Text(a.reason, style: note()),
            ],
            smallGap,
            Wrap(
              spacing: 6,
              children: [
                button('Details', () => visitDetail(a, display)),
                if (user.isDoctor) ...[
                  if (s.hasData)
                    button('Patient info', () => personDetail(display, person)),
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
                  button('Cancel', () => confirmCancel(a, display)),
              ],
            ),
          ]),
        );
      },
    );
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

  List<(String, IconData)> get pages => [
    ('Home', Icons.home_outlined),
    if (user.isPatient) ...[
      ('Doctors', Icons.groups_outlined),
      ('Bookings', Icons.event_note),
      ('Profile', Icons.person_outline),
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
    if (user.isPatient && (i == 0 || i == 1)) doctors = slots.directory();
    if (user.isDoctor && pages[i].$1 == 'Hours') {
      hours = availability.watchAvailability(user.id);
    }
  });
  Widget content() => switch (pages[index].$1) {
    'Doctors' when user.isPatient => directory(),
    'Profile' => profile(),
    'Bookings' when user.isPatient => list(bookings, appointment),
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
    final pageTitle = switch (pages[index].$1) {
      'Doctors' => user.isPatient ? 'Our doctors' : 'Doctors',
      'Bookings' when user.isPatient => 'My appointments',
      'Schedule' => 'My schedule',
      'Hours' => 'Days & hours',
      _ => pages[index].$1,
    };
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (popped, result) {
        if (!popped) select(0);
      },
      child: Scaffold(
        appBar: index == 0
            ? null
            : AppBar(
                title: Text(pageTitle),
                leadingWidth: 70,
                toolbarHeight: 138,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Center(
                    child: RoundAction(
                      Icons.chevron_left,
                      'Home',
                      () => select(0),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: user.isPatient && index == 1
                        ? RoundAction(
                            Icons.refresh,
                            'Refresh doctors',
                            () => select(1),
                          )
                        : user.isPatient && index == 2
                        ? RoundAction(Icons.add, 'New booking', () => select(1))
                        : RoundAction(
                            Icons.logout,
                            'Sign out',
                            widget.onLogout ?? () => AuthService().logout(),
                          ),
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
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                destinations: [
                  for (final page in pages)
                    NavigationDestination(icon: Icon(page.$2), label: page.$1),
                ],
              ),
      ),
    );
  }
}
