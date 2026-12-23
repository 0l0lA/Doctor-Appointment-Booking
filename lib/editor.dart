import 'package:flutter/material.dart';

import 'services/error_messages.dart';

class Editor extends StatefulWidget {
  const Editor({
    super.key,
    required this.label,
    required this.fields,
    required this.save,
  });
  final String label;
  final Map<String, String> fields;
  final Future<void> Function(Map<String, String>) save;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  late final values = Map.of(widget.fields);
  bool busy = false;
  String? error;
  String? validate(String field, String input) {
    final value = input.trim();
    if (field == 'Bio' || field == 'Reason') return null;
    if (value.isEmpty) return 'Required';
    if (field == 'Email' &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Enter a valid email';
    }
    if (field == 'Phone' && !RegExp(r'^\+?\d{7,15}$').hasMatch(value)) {
      return 'Enter 7 to 15 digits';
    }
    if (field == 'Password' && input.length < 6) {
      return 'Use at least 6 characters';
    }
    if (field == 'Confirm password' && input != values['Password']) {
      return 'Passwords do not match';
    }
    return null;
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(values);
    } catch (e) {
      if (mounted) setState(() => error = errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final field in values.keys)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextFormField(
              enabled: !busy,
              initialValue: values[field],
              keyboardType: switch (field) {
                'Phone' => TextInputType.phone,
                'Email' => TextInputType.emailAddress,
                _ => TextInputType.text,
              },
              autocorrect: !field.toLowerCase().contains('password'),
              decoration: InputDecoration(labelText: field),
              obscureText: field.toLowerCase().contains('password'),
              validator: (s) => validate(field, s ?? ''),
              onChanged: (s) => values[field] = s,
            ),
          ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: busy ? null : submit,
            child: Text(busy ? 'Saving…' : widget.label),
          ),
        ),
      ],
    ),
  );
}
