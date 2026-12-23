part of 'screens.dart';

class _BookingHeader extends StatelessWidget {
  const _BookingHeader(this.name, this.step);
  final String name;
  final int step;

  @override
  Widget build(BuildContext context) => _stack([
    Row(
      children: [
        for (int n = 1; n <= 3; n++)
          Expanded(
            child: Container(
              margin: EdgeInsets.only(right: n == 3 ? 0 : 6),
              height: 7,
              decoration: BoxDecoration(
                color: n <= step ? blue : line,
                borderRadius: radius,
              ),
            ),
          ),
      ],
    ),
    smallGap,
    Text(
      'Step $step of 3 · ${step == 1 ? 'Choose a date' : 'Choose a time'}',
      style: note(12),
    ),
    gap,
    Panel(
      shadow: false,
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          Initials(name),
          _space,
          Expanded(
            child: _stack([
              Text(name, style: strong(15)),
              Text('MediBook Clinic', style: note(12)),
            ]),
          ),
        ],
      ),
    ),
    gap,
  ]);
}

class _ChooseDay extends StatefulWidget {
  const _ChooseDay(this.title, this.doctor, this.start, this.today);
  final String title, doctor;
  final DateTime start, today;
  @override
  State<_ChooseDay> createState() => _ChooseDayState();
}

class _ChooseDayState extends State<_ChooseDay> {
  late DateTime day = widget.start;
  @override
  Widget build(BuildContext context) => _Page(
    widget.title,
    _stack([
      _BookingHeader(widget.doctor, 1),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(color: pale, borderRadius: radius),
        child: Row(
          children: [
            const Icon(Icons.place_outlined, color: blue, size: 18),
            _space,
            Expanded(
              child: Text(
                'In-clinic visit · pay at the clinic',
                style: strong(13, blueText),
              ),
            ),
          ],
        ),
      ),
      gap,
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: CalendarDatePicker(
          initialDate: widget.start,
          firstDate: widget.today,
          lastDate: DateTime(widget.start.year + 2),
          onDateChanged: (d) => setState(() => day = d),
        ),
      ),
    ]),
    footer: Row(
      children: [
        Flexible(
          child: _stack([
            Text('Selected', style: note(12)),
            Text(_shortDay(context, day), style: strong(14)),
          ]),
        ),
        _space,
        Expanded(
          flex: 2,
          child: BlueButton('Continue', () => Navigator.pop(context, day)),
        ),
      ],
    ),
  );
}

class _ChooseTime extends StatefulWidget {
  const _ChooseTime(
    this.doctor,
    this.day,
    this.open,
    this.submit, {
    required this.reschedule,
  });
  final String doctor;
  final DateTime day;
  final List<String> open;
  final Future<void> Function(String time, String reason) submit;
  final bool reschedule;
  @override
  State<_ChooseTime> createState() => _ChooseTimeState();
}

class _ChooseTimeState extends State<_ChooseTime> {
  String? selected;
  bool saving = false;
  @override
  Widget build(BuildContext context) {
    final times = widget.open;
    return PopScope(
      canPop: !saving,
      child: _Page(
        widget.reschedule ? 'Reschedule' : 'Book appointment',
        _stack([
          _BookingHeader(widget.doctor, 2),
          Row(
            children: [
              Expanded(
                child: Text(_shortDay(context, widget.day), style: strong(16)),
              ),
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(context),
                child: const Text('Back'),
              ),
            ],
          ),
          if (times.isEmpty) ...[
            gap,
            Text('No free times', style: strong(18)),
            smallGap,
            Text('Choose another date to see more times.', style: note(14)),
          ],
          for (final (label, icon, slots) in [
            (
              'Morning',
              Icons.wb_sunny_outlined,
              times.where((v) => v.compareTo('12:00') < 0),
            ),
            (
              'Afternoon',
              Icons.schedule,
              times.where(
                (v) => v.compareTo('12:00') >= 0 && v.compareTo('17:00') < 0,
              ),
            ),
            (
              'Evening',
              Icons.nightlight_outlined,
              times.where((v) => v.compareTo('17:00') >= 0),
            ),
          ])
            if (slots.isNotEmpty) ...[
              gap,
              Row(
                children: [
                  Icon(icon, color: blue, size: 18),
                  _space,
                  Text(label, style: strong(14)),
                  _space,
                  Text('· ${slots.length}', style: note()),
                ],
              ),
              smallGap,
              LayoutBuilder(
                builder: (context, box) {
                  final columns = box.maxWidth < 265 ? 2 : 3;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final t in slots)
                        SizedBox(
                          width: (box.maxWidth - (columns - 1) * 10) / columns,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              side: BorderSide(
                                color: selected == t ? blue : line,
                              ),
                              foregroundColor: selected == t ? white : ink,
                              backgroundColor: selected == t ? blue : white,
                              textStyle: strong(13),
                            ),
                            onPressed: saving
                                ? null
                                : () => setState(() => selected = t),
                            child: Text(t),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          if (selected != null) ...[
            gap,
            gap,
            if (!widget.reschedule)
              Text('Reason for visit (optional)', style: strong(13)),
            ClinicForm(
              fields: {if (!widget.reschedule) 'Reason': ''},
              label: widget.reschedule ? 'Confirm new time' : 'Confirm booking',
              save: (values) async {
                setState(() => saving = true);
                try {
                  await widget.submit(selected!, values['Reason'] ?? '');
                  if (context.mounted) Navigator.pop(context, selected);
                } finally {
                  if (mounted) setState(() => saving = false);
                }
              },
            ),
          ],
        ]),
      ),
    );
  }
}
