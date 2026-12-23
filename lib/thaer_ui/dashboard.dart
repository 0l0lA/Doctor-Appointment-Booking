part of 'screens.dart';

const _space = SizedBox(width: 12);

double _topInset(BuildContext context) =>
    (58 - MediaQuery.viewPaddingOf(context).top).clamp(12.0, 58.0);

Widget _stack(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: children,
);

String _shortDay(BuildContext context, DateTime day) =>
    MaterialLocalizations.of(context).formatMediumDate(day);

class _Metric extends StatelessWidget {
  const _Metric(this.icon, this.number, this.label);
  final IconData icon;
  final int number;
  final String label;
  @override
  Widget build(BuildContext context) => Panel(
    shadow: false,
    padding: const EdgeInsets.all(14),
    child: _stack([
      SymbolTile(icon, side: 36),
      smallGap,
      Text('$number', style: bold(22)),
      Text(label, style: note(12)),
    ]),
  );
}

Widget _pair(Widget first, Widget second) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: first),
      _space,
      Expanded(child: second),
    ],
  ),
);

class _WeekChart extends StatelessWidget {
  const _WeekChart(this.data, this.title);
  final Map<DateTime, int> data;
  final String title;
  @override
  Widget build(BuildContext context) {
    final peak = data.values.fold<int>(1, (a, b) => a > b ? a : b);
    final dates = MaterialLocalizations.of(context);
    return Panel(
      child: _stack([
        Row(
          children: [
            Expanded(child: Text(title, style: strong(15))),
            Text('Last 7 days', style: note(12)),
          ],
        ),
        gap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final day in data.entries)
              Expanded(
                child: Semantics(
                  label: '${dates.formatMediumDate(day.key)}, ${day.value}',
                  excludeSemantics: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${day.value}', style: strong(11)),
                      const SizedBox(height: 4),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 3 + 57 * day.value / peak,
                        decoration: BoxDecoration(
                          color: DateUtils.isSameDay(day.key, DateTime.now())
                              ? blue
                              : ice,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      smallGap,
                      Text(
                        const [
                          'Mo',
                          'Tu',
                          'We',
                          'Th',
                          'Fr',
                          'Sa',
                          'Su',
                        ][day.key.weekday - 1],
                        style: note(11),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ]),
    );
  }
}

extension _Dashboard on _ClinicState {
  Widget dashboard() {
    if (user.isAdmin) {
      return FutureBuilder<DashboardStats>(
        future: admin.getDashboardStats(),
        builder: (_, snap) {
          if (snap.hasError) {
            return Center(child: Text(errorMessage(snap.error!)));
          }
          return snap.hasData
              ? _overview(_adminHome(snap.data!))
              : const Center(child: CircularProgressIndicator());
        },
      );
    }
    return StreamBuilder<List<AppointmentModel>>(
      stream: bookings,
      builder: (_, snap) {
        if (snap.hasError) {
          return Center(child: Text(errorMessage(snap.error!)));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final upcoming = snap.data!.where((a) => a.isUpcoming).toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
        return _overview(
          user.isDoctor
              ? _doctorHome(snap.data!, upcoming)
              : _patientHome(upcoming.firstOrNull),
        );
      },
    );
  }

  Widget _overview(List<Widget> items) {
    final hour = DateTime.now().hour;
    final greeting = user.isAdmin
        ? 'Admin'
        : user.isDoctor
        ? 'Welcome back'
        : hour < 12
        ? 'Good morning'
        : hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    return ListView(
      padding: EdgeInsets.fromLTRB(20, _topInset(context), 20, 16),
      children: [
        Row(
          children: [
            Initials(user.name, round: true, size: 46),
            _space,
            Expanded(
              child: _stack([
                Text(greeting, style: note(12)),
                Text(user.isAdmin ? 'Overview' : user.name, style: strong(18)),
              ]),
            ),
            RoundAction(
              Icons.logout,
              'Sign out',
              widget.onLogout ?? () => AuthService().logout(),
            ),
          ],
        ),
        gap,
        ...items,
      ],
    );
  }

  List<Widget> _patientHome(AppointmentModel? next) => [
    Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const SymbolTile(Icons.location_on_outlined),
          _space,
          Expanded(
            child: _stack([
              Text('MediBook Clinic', style: strong(14)),
              Text('Abdoun, Amman', style: note(11)),
            ]),
          ),
          IconButton(
            tooltip: 'Find a doctor',
            icon: const Icon(Icons.search, color: blue),
            onPressed: () => select(1),
          ),
        ],
      ),
    ),
    gap,
    BlueSurface(
      Padding(
        padding: const EdgeInsets.all(20),
        child: _stack([
          Row(
            children: [
              Expanded(
                child: Text(
                  'Upcoming appointment',
                  style: type(12, color: white),
                ),
              ),
              if (next != null)
                Pill(next.status.name, fill: Colors.white24, color: white),
            ],
          ),
          gap,
          if (next != null) ...[
            FutureBuilder(
              future: db.collection('users').doc(next.doctorId).get(),
              builder: (_, s) {
                final name =
                    s.data?.data()?['name'] as String? ??
                    (s.connectionState == ConnectionState.waiting
                        ? '…'
                        : 'Unavailable');
                return Row(
                  children: [
                    Initials(name, fill: white),
                    _space,
                    Expanded(
                      child: _stack([
                        Text(name, style: strong(15, white)),
                        Text(
                          'MediBook Clinic · Abdoun',
                          style: note(12, white),
                        ),
                      ]),
                    ),
                  ],
                );
              },
            ),
            gap,
            InkWell(
              onTap: () => select(2),
              child: _dateStrip(context, next, inverse: true),
            ),
          ] else ...[
            Text('No upcoming visits', style: bold(21, white)),
            gap,
            TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: white,
                padding: inset,
              ),
              onPressed: () => select(1),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Book appointment'),
            ),
          ],
        ]),
      ),
    ),
    smallGap,
    Row(
      children: [
        Expanded(child: Text('Our doctors', style: strong(16))),
        TextButton(onPressed: () => select(1), child: const Text('See all')),
      ],
    ),
    FutureBuilder(
      future: doctors,
      builder: (_, s) {
        if (s.hasError) return Text(errorMessage(s.error!));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) return const Text('No doctors available');
        return _stack([
          for (final (d, day) in s.data!.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InkWell(
                borderRadius: radius,
                onTap: () => perform(() => showDoctor(d, day)),
                child: Panel(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Initials(d.name, size: 62),
                      _space,
                      Expanded(
                        child: _stack([
                          Text(d.name, style: strong(15)),
                          Text(_experience(d), style: note(12)),
                          const SizedBox(height: 4),
                          Text(
                            day == null
                                ? 'No working hours'
                                : _shortDay(context, day),
                            style: strong(11, blueText),
                          ),
                        ]),
                      ),
                      const Icon(Icons.chevron_right, color: muted, size: 20),
                    ],
                  ),
                ),
              ),
            ),
        ]);
      },
    ),
  ];

  List<Widget> _doctorHome(
    List<AppointmentModel> all,
    List<AppointmentModel> upcoming,
  ) {
    final today = DateUtils.dateOnly(DateTime.now());
    final days = {
      for (int i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i): 0,
    };
    for (final a in all) {
      final day = DateUtils.dateOnly(a.dateTime);
      if (days.containsKey(day)) days.update(day, (value) => value + 1);
    }
    final pending = all
        .where((a) => a.status == AppointmentStatus.pending)
        .length;
    return [
      _summary(_shortDay(context, today), '${days[today]} appointments today'),
      gap,
      _pair(
        _Metric(
          Icons.people_outline,
          all.map((a) => a.patientId).toSet().length,
          'Unique patients',
        ),
        _Metric(Icons.schedule, pending, 'Pending requests'),
      ),
      const SizedBox(height: 12),
      _pair(
        _Metric(
          Icons.calendar_today_outlined,
          upcoming.length,
          'Upcoming visits',
        ),
        _Metric(
          Icons.task_alt,
          all.where((a) => a.status == AppointmentStatus.completed).length,
          'Completed visits',
        ),
      ),
      gap,
      _WeekChart(days, 'Appointments'),
      smallGap,
      Row(
        children: [
          Expanded(child: Text('Up next', style: strong(16))),
          TextButton(
            onPressed: () => select(
              upcoming.firstOrNull?.status == AppointmentStatus.pending ? 1 : 2,
            ),
            child: const Text('View all'),
          ),
        ],
      ),
      if (upcoming.isEmpty)
        Text('No upcoming visits', style: note())
      else
        Panel(
          child: Row(
            children: [
              const SymbolTile(Icons.calendar_month_outlined),
              _space,
              Expanded(
                child: _stack([
                  Text(when(upcoming.first.dateTime), style: strong(14)),
                  Text(upcoming.first.reason, style: note()),
                ]),
              ),
              Status(upcoming.first.status.name),
            ],
          ),
        ),
    ];
  }

  Widget _summary(String title, String value) => BlueSurface(
    Padding(
      padding: const EdgeInsets.all(20),
      child: _stack([
        Text(title, style: note(12, white)),
        smallGap,
        Text(value, style: bold(user.isAdmin ? 34 : 20, white)),
      ]),
    ),
  );

  List<Widget> _adminHome(DashboardStats s) => [
    _summary('Bookings today', '${s.appointmentsToday}'),
    gap,
    _pair(
      _Metric(Icons.people_outline, s.patients, 'Total patients'),
      _Metric(
        Icons.medical_information_outlined,
        s.activeDoctors,
        'Active doctors',
      ),
    ),
    const SizedBox(height: 12),
    _pair(
      _Metric(Icons.access_time_outlined, s.pending, 'Pending requests'),
      _Metric(Icons.calendar_month_outlined, s.appointments, 'Total bookings'),
    ),
    gap,
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, page) in pages.indexed.skip(1))
          _shortcut(page.$1, page.$2, () => select(i)),
        _shortcut('Statistics', Icons.bar_chart, () => showStats(s)),
      ],
    ),
    gap,
    _WeekChart(s.lastSevenDays, 'New bookings'),
    gap,
    Text('Booking outcomes', style: strong(16)),
    smallGap,
    Text(
      '${s.confirmed} confirmed · ${s.completed} completed · ${s.cancelled} cancelled or rejected',
      style: note(),
    ),
  ];

  Widget _shortcut(String name, IconData icon, VoidCallback onTap) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Column(
        children: [
          SymbolTile(icon, side: 54),
          smallGap,
          Text(name, style: strong(11), textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}
