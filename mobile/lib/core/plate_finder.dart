import 'dart:math';
import 'dart:ui';

/// One line of text seen in a photograph, and where it is.
typedef SeenLine = ({String text, Rect box});

/// Picks the vehicle's registration number out of all the text in a photograph,
/// or returns null when nothing there looks like one. Phone numbers, permits,
/// brand names and slogans are passed over.
String? findPlate(List<SeenLine> seen) {
  final lines = [
    for (final line in seen)
      if (_clean(line.text).isNotEmpty) line,
  ];
  _Plate? best;
  for (final line in lines) {
    for (final chain in _chainsFrom(line, lines)) {
      final plate = _bestIn(chain);
      if (plate != null && (best == null || plate.score > best.score)) best = plate;
    }
  }
  return best?.number;
}

typedef _Plate = ({String number, double score});

String _clean(String text) => text
    .toUpperCase()
    // Dirt and screws are sometimes read as accents.
    .replaceAll(RegExp('[ÀÁÂÃÄÅ]'), 'A')
    .replaceAll(RegExp('[ÇĆČ]'), 'C')
    .replaceAll(RegExp('[ÈÉÊË]'), 'E')
    .replaceAll(RegExp('[ÙÚÛÜ]'), 'U')
    .replaceAll(RegExp('[ŚŠ]'), 'S')
    .replaceAll(RegExp('[ŹŻŽ]'), 'Z')
    .replaceAll(RegExp('[^A-Z0-9]'), '');

// --- Lines that belong together ----------------------------------------------

/// The line itself, then the line followed by what is right of it or below it:
/// a plate can have two rows, and one row can be seen as separate pieces.
Iterable<List<SeenLine>> _chainsFrom(SeenLine start, List<SeenLine> lines, [List<SeenLine> before = const []]) sync* {
  final chain = [...before, start];
  yield chain;
  if (chain.length == 4 || chain.fold(0, (n, line) => n + _clean(line.text).length) >= _longest) return;
  for (final next in lines) {
    if (!chain.contains(next) && _follows(chain, next)) yield* _chainsFrom(next, lines, chain);
  }
}

bool _follows(List<SeenLine> chain, SeenLine next) {
  final last = chain.last.box;
  final box = next.box;
  final small = min(last.height, box.height);
  final large = max(last.height, box.height);
  // The characters of one plate are about the same size.
  if (small <= 0 || large > small * 2) return false;
  final sameRow = (last.center.dy - box.center.dy).abs() < small * 0.5;
  if (sameRow) return box.left > last.center.dx && box.left - last.right < large * 2;
  // A new row starts under the first one.
  final first = chain.first.box;
  final gap = box.top - last.bottom;
  return box.center.dy > last.center.dy &&
      gap < small &&
      gap > -small * 0.5 &&
      box.left < first.right &&
      box.right > first.left;
}

// --- Numbers inside the text -------------------------------------------------

const _longest = 11;

/// Looks at whole words only, so part of a phone number is never taken.
_Plate? _bestIn(List<SeenLine> chain) {
  final size = chain.map((line) => line.box.height).reduce(max);
  final words = [
    for (final line in chain)
      for (final word in line.text.split(RegExp(r'\s+')))
        if (_clean(word).isNotEmpty) _clean(word),
  ];
  _Plate? best;
  for (var from = 0; from < words.length; from++) {
    var text = '';
    for (var to = from; to < words.length && text.length <= _longest + 3; to++) {
      text += words[to];
      // The small "IND" of a high security plate can stick to the number, and
      // is rarely read correctly itself.
      for (var extra = 0; extra <= 3 && extra < words[from].length; extra++) {
        final match = _match(text.substring(extra));
        if (match == null || extra > 0 && match.doubt > 1) continue;
        // The plate of the photographed vehicle is the large one, not one behind it.
        final score = size * pow(0.75, match.doubt + (extra > 0 ? 1 : 0));
        if (best == null || score > best.score) best = (number: match.number, score: score);
      }
    }
  }
  return best;
}

const _states = {
  'AN', 'AP', 'AR', 'AS', 'BR', 'CG', 'CH', 'DD', 'DL', 'DN', 'GA', 'GJ', 'HP', 'HR', 'JH', 'JK', 'KA', 'KL', //
  'LA', 'LD', 'MH', 'ML', 'MN', 'MP', 'MZ', 'NL', 'OD', 'OR', 'PB', 'PY', 'RJ', 'SK', 'TG', 'TN', 'TR', 'TS', //
  'UA', 'UK', 'UP', 'WB',
};

// Characters that look alike on a plate, by what the position calls for.
const _asDigit = {'O': '0', 'Q': '0', 'D': '0', 'I': '1', 'L': '1', 'Z': '2', 'S': '5', 'G': '6', 'B': '8'};
const _asState = {'1': 'L', '2': 'Z', '4': 'A', '5': 'S', '6': 'G', '8': 'B'};
// The letters I and O are never issued in a series.
const _asSeries = {'O': 'D', '0': 'D', '2': 'Z', '4': 'A', '5': 'S', '6': 'G', '8': 'B'};

typedef _Match = ({String number, double doubt});

/// Fits text to the layouts in use. A look-alike character is corrected only
/// because of its position, and each correction makes the match more doubtful.
_Match? _match(String text) {
  if (text.length < 7 || text.length > _longest) return null;
  _Match? best;
  void consider(_Match? match) {
    if (match != null && (best == null || match.doubt < best!.doubt)) best = match;
  }

  consider(_bharat(text));
  for (final district in [2, 1]) {
    for (var series = 1; series <= 3; series++) {
      consider(_standard(text, district, series));
    }
  }
  return best;
}

/// Bharat series: 22 BH 1234 AA.
_Match? _bharat(String text) {
  if (text.length < 9 || text.length > 10) return null;
  final year = _digits(text.substring(0, 2));
  final middle = text.substring(2, 4).replaceAll('8', 'B');
  final serial = _digits(text.substring(4, 8));
  final series = _series(text.substring(8));
  if (year == null || serial == null || series == null || middle != 'BH' || int.parse(year) < 21) return null;
  return _checked(text, '$year$middle$serial$series');
}

/// UK 04 AB 1234, DL 1C AB 1234. Very old numbers without series letters are
/// left out: far more often, the letters were there but could not be read.
_Match? _standard(String text, int districtLength, int seriesLength) {
  final seriesAt = 2 + districtLength;
  final serialAt = seriesAt + seriesLength;
  final serialLength = text.length - serialAt;
  if (serialLength < 1 || serialLength > 4) return null;
  final state = _state(text.substring(0, 2));
  final district = _digits(text.substring(2, seriesAt), all: state == 'DL');
  final series = _series(text.substring(seriesAt, serialAt));
  final serial = _digits(text.substring(serialAt));
  if (state == null || district == null || series == null || serial == null) return null;
  if (int.parse(district) == 0 || int.parse(serial) == 0) return null;
  return _checked(text, '$state$district$series$serial', short: serialLength < 4);
}

/// A [short] serial must be read perfectly, and loses against a complete number.
_Match? _checked(String text, String number, {bool short = false}) {
  final changes = [for (var i = 0; i < text.length; i++) i].where((i) => text[i] != number[i]).length;
  if (changes > (short ? 0 : 3)) return null;
  return (number: number, doubt: changes + (short ? 2.5 : 0));
}

String? _replace(String text, Map<String, String> lookAlikes, RegExp valid) {
  final result = text.split('').map((c) => lookAlikes[c] ?? c).join();
  return valid.hasMatch(result) ? result : null;
}

String? _state(String text) {
  final state = _replace(text, _asState, RegExp(r'^[A-Z0]{2}$'));
  if (state == null) return null;
  return [state.replaceAll('0', 'O'), state.replaceAll('0', 'D')].where(_states.contains).firstOrNull;
}

String? _series(String text) => _replace(text, _asSeries, RegExp(r'^[A-Z]*$'));

/// At least half must have been read as digits, so that words never become
/// numbers. [all] lifts that for Delhi, whose single digit is often misread.
String? _digits(String text, {bool all = false}) {
  final real = text.replaceAll(RegExp('[^0-9]'), '').length;
  if (!all && real * 2 < text.length) return null;
  return _replace(text, _asDigit, RegExp(r'^\d+$'));
}
