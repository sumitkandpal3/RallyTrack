import 'package:flutter/services.dart';

/// Uppercase, no spaces or hyphens, Hindi digits as 0-9. Mirrors the server.
String normalizeRegistration(String input) {
  final ascii = input.replaceAllMapped(
    RegExp('[\u0966-\u096f]'),
    (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0966 + 0x30),
  );
  return ascii.toUpperCase().replaceAll(RegExp(r'[\s\-.·•]'), '');
}

/// Catches obvious mistakes early. The server decides, and unusual but possible
/// numbers are let through for the administrator to check.
bool isPossibleRegistration(String input) {
  final number = normalizeRegistration(input);
  return RegExp(r'^[A-Z0-9]{4,12}$').hasMatch(number) &&
      number.contains(RegExp(r'\d')) &&
      number.contains(RegExp('[A-Z]'));
}

/// Shows the number as it will be saved while it is being typed.
class RegistrationFormatter extends TextInputFormatter {
  const RegistrationFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    String clean(String s) => normalizeRegistration(s).replaceAll(RegExp('[^A-Z0-9]'), '');
    final text = clean(newValue.text);
    if (text.length > 12) return oldValue;
    final cursor = newValue.selection.end;
    final before = cursor < 0 ? text.length : clean(newValue.text.substring(0, cursor)).length;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: before));
  }
}
