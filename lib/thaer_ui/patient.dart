part of 'screens.dart';

String _experience(ClinicDoctor d) => d.experienceYears > 0
    ? 'MediBook Clinic · ${d.experienceYears} yrs exp.'
    : 'MediBook Clinic';

Widget _dateStrip(
  BuildContext context,
  AppointmentModel a, {
  bool inverse = false,
}) {
  final color = inverse ? white : blueText;
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: inverse ? Colors.white12 : pale,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        for (final (icon, value) in [
          (Icons.calendar_month_outlined, _shortDay(context, a.dateTime)),
          (Icons.schedule, a.time),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Flexible(child: Text(value, style: strong(12, color))),
            ],
          ),
      ],
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page(this.title, this.body, {this.footer, this.hero = false});
  final String title;
  final Widget body;
  final Widget? footer;
  final bool hero;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        if (hero)
          Container(
            height: 246,
            decoration: const BoxDecoration(
              color: blue,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
            ),
          ),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, _topInset(context), 20, 18),
                children: [
                  Row(
                    children: [
                      RoundAction(
                        Icons.arrow_back_ios_new,
                        'Back',
                        () => Navigator.pop(context),
                        inverse: hero,
                      ),
                      Expanded(
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: strong(18, hero ? white : ink),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                  const SizedBox(height: 24),
                  body,
                ],
              ),
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: footer == null
        ? null
        : Material(
            color: white,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: Align(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: footer,
                  ),
                ),
              ),
            ),
          ),
  );
}

Widget _row(IconData icon, String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    children: [
      SymbolTile(icon),
      _space,
      Expanded(
        child: _stack([
          Text(label, style: note(12)),
          Text(value, style: strong(14)),
        ]),
      ),
    ],
  ),
);

extension _Patient on _ClinicState {
  Widget doctorCard(ClinicDoctor d, DateTime? next) => Panel(
    margin: const EdgeInsets.fromLTRB(20, 6, 20, 8),
    padding: const EdgeInsets.all(14),
    child: _stack([
      Row(
        children: [
          Initials(d.name, size: 60),
          _space,
          Expanded(
            child: _stack([
              Text(d.name, style: strong(15)),
              Text(_experience(d), style: note(12)),
              if (d.fee > 0) Text('JOD ${d.fee}', style: note(12)),
            ]),
          ),
        ],
      ),
      smallGap,
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        children: [
          TextButton(
            onPressed: () => perform(() => showDoctor(d, next)),
            child: const Text('View profile'),
          ),
          if (next != null)
            Text('Next · ${when(next)}', style: strong(12, blueText))
          else
            Text('No working hours', style: note()),
        ],
      ),
      if (next != null)
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(86, 40)),
            onPressed: () =>
                perform(() => choose(d.id, name: d.name, first: next)),
            child: const Text('Book'),
          ),
        ),
    ]),
  );

  Future<void> showDoctor(ClinicDoctor d, DateTime? next) async {
    final book = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/patient/doctor-profile'),
        builder: (page) => _Page(
          'Doctor profile',
          _stack([
            Panel(
              child: Column(
                children: [
                  const SizedBox(width: double.infinity, height: 6),
                  Initials(d.name, round: true, size: 84),
                  gap,
                  Text(d.name, style: strong(19), textAlign: TextAlign.center),
                  Text('MediBook Clinic', style: note(14)),
                  gap,
                  if (d.experienceYears > 0) ...[
                    Text('${d.experienceYears} yrs', style: bold(16)),
                    Text('Experience', style: note(11)),
                  ],
                ],
              ),
            ),
            gap,
            if (d.bio.isNotEmpty) ...[
              Text('About', style: strong(15)),
              smallGap,
              Text(d.bio, style: note(14)),
              gap,
            ],
            Panel(
              child: _stack([
                _row(
                  Icons.schedule,
                  'Next available',
                  next == null ? 'No working hours' : when(next),
                ),
                const Divider(color: line),
                _row(Icons.place_outlined, 'Clinic', 'Abdoun, Amman'),
                if (d.phoneNumber.isNotEmpty) ...[
                  const Divider(color: line),
                  _row(Icons.phone_outlined, 'Phone', d.phoneNumber),
                ],
              ]),
            ),
          ]),
          hero: true,
          footer: Row(
            children: [
              if (d.fee > 0) ...[
                Flexible(
                  child: _stack([
                    Text('Fee · pay at clinic', style: note(12)),
                    Text('JOD ${d.fee}', style: bold(18)),
                  ]),
                ),
                _space,
              ],
              if (next != null)
                Expanded(
                  flex: 2,
                  child: BlueButton(
                    'Book appointment',
                    () => Navigator.pop(page, true),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (book != true || !mounted) return;
    if (index != 1) select(1);
    await choose(d.id, name: d.name, first: next);
  }

  Widget profile() => ListView(
    padding: inset,
    children: [
      Panel(
        child: Row(
          children: [
            Initials(user.name, round: true, size: 72),
            _space,
            Expanded(
              child: _stack([
                Text(user.name, style: strong(19)),
                Text(user.email, style: note(12)),
                if (user.phoneNumber.isNotEmpty)
                  Text(user.phoneNumber, style: note(12)),
              ]),
            ),
          ],
        ),
      ),
      gap,
      Panel(
        child: _stack([
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const SymbolTile(Icons.calendar_today_outlined),
            title: const Text('My appointments'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => select(2),
          ),
          const Divider(color: line),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const SymbolTile(Icons.search),
            title: const Text('Our doctors'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => select(1),
          ),
        ]),
      ),
      gap,
      OutlinedButton.icon(
        onPressed: widget.onLogout ?? () => AuthService().logout(),
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
        style: OutlinedButton.styleFrom(
          foregroundColor: danger,
          side: const BorderSide(color: danger),
        ),
      ),
    ],
  );
}
