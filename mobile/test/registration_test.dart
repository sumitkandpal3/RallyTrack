import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rallytrack/core/registration.dart';

void main() {
  test('normalises spaces, hyphens, case and Hindi digits', () {
    expect(normalizeRegistration('uk-04 ab 1234'), 'UK04AB1234');
    expect(normalizeRegistration('UK०४AB१२३४'), 'UK04AB1234');
  });

  test('lets every plausible number through and stops obvious mistakes', () {
    for (final good in ['UK04AB1234', 'DL3CAB1234', '22BH1234AA', '03D153874H']) {
      expect(isPossibleRegistration(good), isTrue, reason: good);
    }
    for (final bad in ['', 'UK', '123456', 'ABCDEF', 'UK04AB1234567']) {
      expect(isPossibleRegistration(bad), isFalse, reason: bad);
    }
  });

  test('keeps the cursor in place while cleaning what is typed', () {
    const formatter = RegistrationFormatter();
    final value = formatter.formatEditUpdate(
      const TextEditingValue(text: 'UK04AB'),
      const TextEditingValue(text: 'UK 04AB', selection: TextSelection.collapsed(offset: 3)),
    );
    expect(value.text, 'UK04AB');
    expect(value.selection.end, 2);
  });
}
