part of 'screens.dart';

extension _Records on _ClinicState {
  Future<void> showStats(DashboardStats s) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (page) => _Page(
        'Statistics',
        _stack([
          _pair(
            _Metric(Icons.calendar_month_outlined, s.appointments, 'Bookings'),
            _Metric(Icons.people_outline, s.patients, 'Patients'),
          ),
          gap,
          Text('Bookings created in the last 7 days', style: strong(15)),
          smallGap,
          _WeekChart(s.lastSevenDays, 'Bookings'),
          gap,
          Panel(
            child: _stack([
              Text('Booking outcomes', style: strong(16)),
              for (final (label, n, color) in [
                ('Completed', s.completed, success),
                ('Confirmed', s.confirmed, blue),
                ('Pending', s.pending, amber),
                ('Cancelled or rejected', s.cancelled, danger),
              ]) ...[
                gap,
                Row(
                  children: [
                    Expanded(child: Text(label, style: note())),
                    Text('$n', style: strong(13)),
                  ],
                ),
                smallGap,
                LinearProgressIndicator(
                  value: s.appointments == 0 ? 0 : n / s.appointments,
                  backgroundColor: canvas,
                  color: color,
                  minHeight: 7,
                  borderRadius: radius,
                ),
              ],
              gap,
              Text(
                'Cancellation rate · ${(s.cancellationRate * 100).toStringAsFixed(1)}%',
                style: note(),
              ),
            ]),
          ),
          gap,
          Panel(
            child: _stack([
              Text(
                'Doctors: ${s.doctors} · Admins: ${s.admins}',
                style: strong(14),
              ),
              smallGap,
              Text('Disabled accounts: ${s.disabledUsers}', style: note()),
            ]),
          ),
        ]),
      ),
    ),
  );

  Future<void> personDetail(String name, Map<String, dynamic>? data) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (page) => _Page(
            'Patient information',
            _stack([
              Panel(
                child: Column(
                  children: [
                    const SizedBox(width: double.infinity, height: 6),
                    Initials(name, round: true, size: 80),
                    gap,
                    Text(name, style: strong(19)),
                    smallGap,
                    Text('Patient', style: note()),
                  ],
                ),
              ),
              gap,
              Panel(
                child: _stack([
                  _row(
                    Icons.phone_outlined,
                    'Phone',
                    data?['phoneNumber'] ?? '—',
                  ),
                  const Divider(color: line),
                  _row(Icons.mail_outline, 'Email', data?['email'] ?? '—'),
                ]),
              ),
            ]),
          ),
        ),
      );

  Future<void> visitDetail(AppointmentModel a, String display) async {
    final patient = user.isAdmin
        ? await db.collection('users').doc(a.patientId).get()
        : null;
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: RouteSettings(name: '/${user.role.name}/appointment-details'),
        builder: (page) => _Page(
          'Appointment details',
          _stack([
            Panel(
              child: Row(
                children: [
                  Initials(display, size: 64),
                  _space,
                  Expanded(
                    child: _stack([
                      Text(display, style: strong(16)),
                      Text(
                        user.isDoctor ? 'Patient' : 'MediBook Clinic',
                        style: note(12),
                      ),
                      smallGap,
                      Status(a.status.name),
                    ]),
                  ),
                ],
              ),
            ),
            gap,
            Panel(
              child: _stack([
                _row(
                  Icons.calendar_month_outlined,
                  'Date & time',
                  when(a.dateTime),
                ),
                if (a.reason.isNotEmpty) ...[
                  const Divider(color: line),
                  _row(
                    Icons.medical_services_outlined,
                    'Visit',
                    'Reason: ${a.reason}',
                  ),
                ],
                const Divider(color: line),
                _row(
                  Icons.person_outline,
                  'Patient information',
                  "Patient: ${patient != null ? (patient.data()?['name'] ?? 'Unavailable') : (user.isDoctor ? display : user.name)}",
                ),
                const Divider(color: line),
                _row(
                  Icons.local_hospital_outlined,
                  'Clinic staff',
                  'Doctor: ${user.isDoctor ? user.name : display}',
                ),
              ]),
            ),
            gap,
            Panel(
              child: Row(
                children: [
                  Text('Booking ID', style: note()),
                  _space,
                  Expanded(
                    child: SelectableText(
                      a.id,
                      style: strong(12),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> confirmCancel(AppointmentModel a, String name) async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: white,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (page) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: _stack([
            Row(
              children: [
                const SymbolTile(Icons.calendar_month_outlined, side: 52),
                _space,
                Expanded(
                  child: _stack([
                    Text('Cancel appointment?', style: strong(19)),
                    Text(name, style: note()),
                  ]),
                ),
              ],
            ),
            gap,
            _dateStrip(page, a),
            gap,
            Text(
              'The time will be available for someone else to book.',
              style: note(14),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(page, false),
                    child: const Text('Back'),
                  ),
                ),
                _space,
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xffc62828),
                    ),
                    onPressed: () => Navigator.pop(page, true),
                    child: const Text(
                      'Confirm cancellation',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ]),
        ),
      ),
    );
    if (confirm == true && mounted) await appointments.cancelAppointment(a.id);
  }

  Future<void> history(String id) async {
    final past = await appointments.visits(id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (page) => _Page(
          'Patient visits',
          _stack([
            if (past.isEmpty) const Text('No past visits'),
            for (final record in past)
              Panel(
                margin: const EdgeInsets.only(bottom: 14),
                child: _stack([
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _shortDay(page, record.visitDate),
                          style: strong(15),
                        ),
                      ),
                      const Status('completed'),
                    ],
                  ),
                  Text(record.visitTime, style: note(12)),
                  gap,
                  Text('Reason', style: note()),
                  Text(record.reason, style: strong(14)),
                  gap,
                  Text('Doctor notes', style: note()),
                  Text(record.doctorNotes, style: strong(14)),
                ]),
              ),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(page),
                child: const Text('Close'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
