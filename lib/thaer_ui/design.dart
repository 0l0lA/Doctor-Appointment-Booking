import 'package:flutter/material.dart';
import '../editor.dart';

const blue = Color(0xff2563eb);
const ink = Color(0xff1e293b);
const muted = Color(0xff64748b);
const canvas = Color(0xfff8fafc);
const line = Color(0xffe2e8f0);
const pale = Color(0xffeff6ff);
const ice = Color(0xffdbeafe);
const blueText = Color(0xff1d4ed8);
const danger = Color(0xffef4444);
const success = Color(0xff22c55e);
const amber = Color(0xfff59e0b);
const white = Colors.white;
const radius = BorderRadius.all(Radius.circular(20));
const gap = SizedBox(height: 16);
const smallGap = SizedBox(height: 8);
const inset = EdgeInsets.symmetric(horizontal: 20);
const softShadow = [
  BoxShadow(color: Color(0x090f172a), blurRadius: 20, offset: Offset(0, 7)),
  BoxShadow(color: Color(0x060f172a), blurRadius: 3, offset: Offset(0, 2)),
];
const buttonShadow = [
  BoxShadow(color: Color(0x402563eb), blurRadius: 18, offset: Offset(0, 9)),
];

TextStyle type(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w400,
  double height = 1.4,
}) => TextStyle(
  fontFamily: 'Poppins',
  fontFamilyFallback: const ['Cairo'],
  fontSize: size,
  fontWeight: weight,
  height: height,
  color: color,
  letterSpacing: 0,
);
TextStyle strong(double size, [Color color = ink]) =>
    type(size, color: color, weight: FontWeight.w600);
TextStyle bold(double size, [Color color = ink]) =>
    type(size, color: color, weight: FontWeight.w700, height: 1.25);
TextStyle note([double size = 13, Color color = muted]) =>
    type(size, color: color);

ThemeData clinicTheme() {
  const palette = ColorScheme.light(
    primary: blue,
    onPrimary: white,
    secondary: blue,
    primaryContainer: ice,
    onPrimaryContainer: ink,
    secondaryContainer: pale,
    onSecondaryContainer: blueText,
    onSurface: ink,
    surface: white,
    surfaceContainerLow: canvas,
    surfaceContainerHighest: line,
    surfaceContainer: white,
    outlineVariant: line,
    outline: muted,
    error: danger,
    onSurfaceVariant: muted,
  );
  const outline = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
    borderSide: BorderSide(color: line, width: 1.5),
  );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  final btn = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 54)),
    shape: const WidgetStatePropertyAll(shape),
    textStyle: WidgetStatePropertyAll(strong(15)),
  );
  return ThemeData(
    colorScheme: palette,
    fontFamily: 'Poppins',
    fontFamilyFallback: const ['Cairo'],
    scaffoldBackgroundColor: canvas,
    textTheme: TextTheme(
      displaySmall: bold(34),
      headlineMedium: bold(26),
      headlineSmall: bold(26),
      titleLarge: strong(19),
      titleMedium: strong(15),
      titleSmall: strong(13),
      bodyLarge: type(14),
      bodyMedium: type(14),
      bodySmall: note(),
      labelLarge: strong(14),
      labelMedium: strong(13),
      labelSmall: strong(11),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: ink,
      centerTitle: true,
      scrolledUnderElevation: 0,
      titleTextStyle: strong(17),
      toolbarHeight: 66,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: white,
      border: outline,
      enabledBorder: outline,
      hintStyle: note(14),
      labelStyle: note(14),
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: blue, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(style: btn),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: btn.copyWith(
        side: const WidgetStatePropertyAll(BorderSide(width: 1.4, color: blue)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: strong(13),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
    ),
    cardTheme: const CardThemeData(
      color: white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: line),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: white,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: white,
      indicatorColor: Colors.transparent,
      height: 80,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => type(
          10,
          weight: FontWeight.w500,
          color: s.contains(WidgetState.selected) ? blue : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 25,
          color: s.contains(WidgetState.selected) ? blue : muted,
        ),
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = white,
    this.margin = EdgeInsets.zero,
    this.outline = line,
    this.round = 20,
    this.shadow = true,
  });
  final Widget child;
  final Color color, outline;
  final double round;
  final bool shadow;
  final EdgeInsetsGeometry padding, margin;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    margin: margin,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(round),
      border: Border.all(color: outline),
      boxShadow: shadow ? softShadow : null,
    ),
    child: child,
  );
}

class Initials extends StatelessWidget {
  const Initials(
    this.name, {
    this.size = 48,
    this.round = false,
    this.fill = ice,
    this.color = blueText,
    super.key,
  });
  final String name;
  final double size;
  final bool round;
  final Color fill, color;
  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .replaceFirst(RegExp(r'^dr\.?\s+', caseSensitive: false), '')
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty);
    final label = words.isEmpty
        ? '?'
        : (words.first.characters.first +
                  (words.length > 1 ? words.last.characters.first : ''))
              .toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(round ? size / 2 : size * .27),
      ),
      child: Text(label, style: strong(size * .315, color)),
    );
  }
}

class SymbolTile extends StatelessWidget {
  const SymbolTile(
    this.icon, {
    super.key,
    this.side = 40,
    this.color = white,
    this.fill = blue,
  });
  final IconData icon;
  final double side;
  final Color color, fill;
  @override
  Widget build(BuildContext context) => Container(
    width: side,
    height: side,
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(side * .31),
    ),
    child: Icon(icon, color: color, size: side * .47),
  );
}

class Pill extends StatelessWidget {
  const Pill(this.label, {this.fill = pale, this.color = blueText, super.key});
  final String label;
  final Color color, fill;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(60),
    ),
    child: Text(label, style: strong(11, color)),
  );
}

class Status extends StatelessWidget {
  const Status(this.value, {super.key});
  final String value;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (value.toLowerCase()) {
      'confirmed' ||
      'completed' ||
      'active' => (const Color(0xffdcfce7), const Color(0xff15803d)),
      'pending' => (const Color(0xfffef3c7), const Color(0xffb45309)),
      'disabled' ||
      'rejected' ||
      'cancelled' => (const Color(0xfffee2e2), const Color(0xffb91c1c)),
      _ => (ice, blueText),
    };
    return Pill(
      value[0].toUpperCase() + value.substring(1),
      fill: bg,
      color: fg,
    );
  }
}

class RoundAction extends StatelessWidget {
  const RoundAction(
    this.icon,
    this.hint,
    this.onTap, {
    super.key,
    this.inverse = false,
  });
  final IconData icon;
  final String hint;
  final VoidCallback onTap;
  final bool inverse;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: hint,
    icon: Icon(icon, size: 22),
    onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: inverse
          ? const Color(0x33ffffff)
          : const Color(0x0f1e293b),
      foregroundColor: inverse ? white : ink,
      fixedSize: const Size.square(44),
    ),
  );
}

class BlueButton extends StatelessWidget {
  const BlueButton(this.label, this.onPressed, {super.key, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      boxShadow: onPressed == null ? null : buttonShadow,
    ),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(label, textAlign: TextAlign.center)),
            if (icon != null) ...[
              const SizedBox(width: 12),
              Icon(icon, size: 18),
            ],
          ],
        ),
      ),
    ),
  );
}

class CalendarMark extends StatelessWidget {
  const CalendarMark({this.size = 56, this.light = false, super.key});
  final double size;
  final bool light;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: light ? white : blue,
      borderRadius: BorderRadius.circular(size * .31),
      boxShadow: light
          ? const [
              BoxShadow(
                color: Color(0x401e3a8a),
                offset: Offset(0, 22),
                blurRadius: 38,
              ),
            ]
          : null,
    ),
    child: CustomPaint(
      size: Size.square(size * .46),
      painter: _CalendarPainter(light ? blue : white),
    ),
  );
}

class _CalendarPainter extends CustomPainter {
  const _CalendarPainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 48);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(3, 8, 45, 45),
        const Radius.circular(9),
      ),
      pen,
    );
    for (final x in [14.5, 33.5]) {
      c.drawLine(Offset(x, 3), Offset(x, 13), pen);
    }
    c.drawLine(const Offset(17, 27.5), const Offset(31, 27.5), pen);
    c.drawLine(const Offset(24, 20.5), const Offset(24, 34.5), pen);
  }

  @override
  bool shouldRepaint(_CalendarPainter old) => old.color != color;
}

class BlueSurface extends StatelessWidget {
  const BlueSurface(this.child, {super.key, this.splash = false});
  final Widget child;
  final bool splash;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(splash ? 0 : 24),
    child: ColoredBox(
      color: blue,
      child: Stack(
        children: [
          Positioned(
            top: splash ? -90 : -58,
            right: splash ? null : -22,
            left: splash ? -120 : null,
            child: Container(
              width: splash ? 360 : 192,
              height: splash ? 360 : 192,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: splash ? 56 : 28,
                  color: splash
                      ? const Color(0x10ffffff)
                      : const Color(0x1fffffff),
                ),
              ),
            ),
          ),
          if (splash)
            Positioned(
              right: -150,
              bottom: 60,
              child: Container(
                width: 380,
                height: 380,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x4d60a5fa),
                ),
              ),
            ),
          child,
        ],
      ),
    ),
  );
}

class ClinicCard extends StatelessWidget {
  const ClinicCard(this.title, this.description, this.actions, {super.key});
  final String title, description;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Panel(
    margin: const EdgeInsets.fromLTRB(20, 6, 20, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: strong(15)),
        if (description.isNotEmpty) ...[
          smallGap,
          Text(description, style: note(13)),
        ],
        if (actions.isNotEmpty) ...[
          smallGap,
          Wrap(spacing: 8, children: actions),
        ],
      ],
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CalendarMark(),
      gap,
      Text('MediBook', style: bold(26)),
      gap,
    ],
  );
}

class ClinicForm extends StatelessWidget {
  const ClinicForm({
    super.key,
    required this.label,
    required this.fields,
    required this.save,
  });
  final String label;
  final Map<String, String> fields;
  final Future<void> Function(Map<String, String>) save;

  @override
  Widget build(BuildContext context) {
    final parent = Theme.of(context);
    return Theme(
      data: parent.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: parent.filledButtonTheme.style?.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size.fromHeight(54)),
          ),
        ),
      ),
      child: Editor(label: label, fields: fields, save: save),
    );
  }
}
