import 'package:flutter/material.dart';

ThemeData clinicTheme() {
  final palette = ColorScheme.fromSeed(seedColor: const Color(0xff00796e));
  const outline = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(14)),
  );
  return ThemeData(
    colorScheme: palette,
    fontFamily: 'Poppins',
    fontFamilyFallback: const ['Cairo'],
    scaffoldBackgroundColor: const Color(0xfff4f8fa),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xfff4f8fa),
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: outline,
      enabledBorder: outline.copyWith(
        borderSide: BorderSide(color: palette.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.outlineVariant),
      ),
    ),
  );
}

class ClinicCard extends StatelessWidget {
  const ClinicCard(this.title, this.description, this.actions, {super.key});
  final String title, description;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(description),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: actions),
          ],
        ],
      ),
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(
        radius: 32,
        backgroundColor: Theme.of(context).colorScheme.primary,
        child: const Icon(
          Icons.health_and_safety_outlined,
          size: 40,
          color: Colors.white,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'MediBook',
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 16),
    ],
  );
}
