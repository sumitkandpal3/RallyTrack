import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rallytrack/core/plate_finder.dart';

SeenLine at(String text, {double x = 100, double y = 100, double h = 40, double? w}) =>
    (text: text, box: Rect.fromLTWH(x, y, w ?? text.length * h * 0.6, h));

String? one(String text) => findPlate([at(text)]);

void main() {
  test('reads the formats in use, however they are written', () {
    const cases = {
      'UK04AB1234': 'UK04AB1234',
      'uk 04 ab 1234': 'UK04AB1234',
      'UK-04-AB-1234': 'UK04AB1234',
      'UK·04 AB•1234': 'UK04AB1234',
      'IND UK 04 TA 5678': 'UK04TA5678', // Commercial, with the security plate mark.
      'INDUK04TA5678': 'UK04TA5678',
      'moUK05NWO792': 'UK05NW0792',
      'KLI4Ć.1580': 'KL14C1580',
      'UK07B8123': 'UK07B8123',
      'DL 1C AB 1234': 'DL1CAB1234',
      'DL3CBA0007': 'DL3CBA0007',
      '22 BH 1234 AA': '22BH1234AA',
      '23BH0456C': '23BH0456C',
      'UP 16 AT 786': 'UP16AT786',
    };
    cases.forEach((seen, number) => expect(one(seen), number, reason: seen));
  });

  test('corrects look-alike characters by their position', () {
    const cases = {
      'UKO4AB1234': 'UK04AB1234',
      'UK04A81234': 'UK04AB1234',
      'UK04AB12E4': null, // Not a look-alike: better to ask than to guess.
      'UK04AB1Z34': 'UK04AB1234',
      'UK045B1234': 'UK04SB1234',
      'DLICAB1234': 'DL1CAB1234',
      '0D02AB1234': 'OD02AB1234',
      '0L3CAB1234': 'DL3CAB1234',
      '22 8H 1234 AA': '22BH1234AA',
      '22BHI234AA': '22BH1234AA',
    };
    cases.forEach((seen, number) => expect(one(seen), number, reason: seen));
  });

  test('joins a plate with two rows, or one seen in pieces', () {
    expect(findPlate([at('UK 04'), at('AB 1234', y: 148)]), 'UK04AB1234');
    expect(findPlate([at('AB 1234', y: 148), at('UK 04')]), 'UK04AB1234', reason: 'in any order');
    expect(findPlate([at('UK04 TA', w: 200), at('5678', x: 130, y: 145)]), 'UK04TA5678');
    expect(findPlate([at('22 BH', w: 160), at('1234 AA', y: 145)]), '22BH1234AA');
    expect(findPlate([at('UK04', w: 100), at('AB', x: 215, w: 50), at('1234', x: 280, w: 100)]), 'UK04AB1234');
    expect(findPlate([at('UK 04', w: 150), at('AB', y: 148, w: 50), at('1234', x: 165, y: 148)]), 'UK04AB1234');
  });

  test('does not join text that is far apart or of another size', () {
    expect(findPlate([at('UK 04'), at('AB 1234', y: 400)]), isNull);
    expect(findPlate([at('UK 04'), at('AB 1234', x: 900, y: 148)]), isNull);
    expect(findPlate([at('UK 04', h: 120), at('AB 1234', y: 225, h: 30)]), isNull);
  });

  test('passes over other text on a vehicle', () {
    for (final other in [
      '', 'MAHINDRA', 'BOLERO', 'SCORPIO-N', 'TATA 407', 'HORN OK PLEASE', 'ALL INDIA PERMIT', 'UK TAXI', //
      '9876543210', '+91 98765 43210', 'MOB 9412345678', 'UK 9412345678', 'GVW 16200 KG', '28/12/2026', '4x4', //
      'HP GAS 1906', 'SPEED 80 KM', 'SCHOOL BUS', 'GOODS CARRIER', 'HP GOLD', 'UP TO DATE', 'XX04AB1234', //
      'UK00AB1234', 'UK04AB0000', '19BH1234AA', 'KA 11 6893', 'UK04AB123456',
    ]) {
      expect(one(other), isNull, reason: other);
    }
    expect(
      findPlate([
        at('MAHINDRA', y: 20, h: 60),
        at('9876543210', y: 500, h: 50),
        at('UK04AB1234', y: 300),
        at('GOVT OF UTTARAKHAND', y: 400),
      ]),
      'UK04AB1234',
    );
  });

  test('prefers the large plate over one in the background', () {
    expect(findPlate([at('UP32CD9999', y: 20, h: 14), at('UKO4AB1234', y: 300, h: 50)]), 'UK04AB1234');
  });

  test('stays quick when a photograph is full of text', () {
    final watch = Stopwatch()..start();
    findPlate([
      for (var i = 0; i < 200; i++) at('AB1', x: (i % 10) * 80, y: (i ~/ 10) * 42, w: 70),
    ]);
    expect(watch.elapsedMilliseconds, lessThan(500));
  });
}
