// Optional preview target. Keeps font registration local to the UI demo
// without changing the team's Flutter manifest or default entry point.
import 'dart:convert';
import 'dart:io';

void main() {
  const families = {
    'Poppins': [
      'poppins-Poppins-Regular.ttf',
      'poppins-Poppins-SemiBold.ttf',
      'poppins-Poppins-Bold.ttf',
    ],
    'Cairo': ['cairo-Cairo.ttf'],
  };
  final output = StringBuffer("""
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:doctor_appointment_booking/thaer_ui/main.dart' as preview;

Future<void> loadPreviewFonts() async {
  Future<ByteData> decode(String data) async => ByteData.sublistView(base64Decode(data));
""");
  for (final entry in families.entries) {
    output.writeln("  { final font = FontLoader('${entry.key}');");
    for (final name in entry.value) {
      final data = File('assets/fonts/$name').readAsBytesSync();
      output.writeln("    font.addFont(decode('${base64Encode(data)}'));");
    }
    output.writeln('    await font.load(); }');
  }
  output.writeln('''
}
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadPreviewFonts();
  preview.main();
}''');
  final file = File('build/thaer_ui/preview.dart');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(output.toString());
  stdout.writeln('flutter run -t build/thaer_ui/preview.dart');
}
