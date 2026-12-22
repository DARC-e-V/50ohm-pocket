import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/rendering/catalog_quantity_speech.dart';

void main() {
  test('quantities preserve decimal digits, signs and scientific notation', () {
    const cases = {
      '146': '146',
      '0,05': '0 Komma null fünf',
      '-12': 'minus 12',
      r'\qty{146}{\mega\hertz}': '146 Megahertz',
      r'\qty{0,0010}{\volt}': '0 Komma null null eins null Volt',
      r'\num{4200000}': '4200000',
      r'\num{-1,25}': 'minus 1 Komma zwei fünf',
      r'\num{+2.5}': 'plus 2 Komma fünf',
      r'\num{\pm 0,1}': 'plus minus 0 Komma eins',
      r'\qty{13,5 \pm 1,5}{\volt}':
          '13 Komma fünf plus minus 1 Komma fünf Volt',
      r'\qty{4,2e6}{\hertz}': '4 Komma zwei mal 10 hoch 6 Hertz',
      r'\num{1e-06}': '1 mal 10 hoch minus 6',
      r'\num{2e+00}': '2',
    };
    for (final entry in cases.entries) {
      expect(catalogQuantitySpeech(entry.key), entry.value, reason: entry.key);
    }
  });

  test('SI prefixes, compound units and denominators have spoken names', () {
    const cases = {
      r'\qty{1}{\milli\hertz}': '1 Millihertz',
      r'\qty{1}{\mega\hertz}': '1 Megahertz',
      r'\qty{10}{\micro\volt}': '10 Mikrovolt',
      r'\qty{2}{\kilo\ohm}': '2 Kiloohm',
      r'\qty{1}{\milli\second}': '1 Millisekunde',
      r'\qty{2}{\milli\second}': '2 Millisekunden',
      r'\qty[per-mode=symbol]{120}{\decibel\micro\volt\per\meter}':
          '120 Dezibel Mikrovolt pro Meter',
      r'\qty{5}{\milli\ampere\hour}': '5 Milliamperestunden',
      r'\qty{1}{\kilo\watt\hour}': '1 Kilowattstunde',
      r'\qty{16}{\milli\meter\squared}': '16 Quadratmillimeter',
      r'\unit[per-mode=symbol]{\ampere\per\milli\meter\squared}':
          'Ampere pro Quadratmillimeter',
      r'\unit{\second\squared}': 'Sekunde zum Quadrat',
      r'\qty{20}{\degreeCelsius}': '20 Grad Celsius',
      r'\qty{180}{\degree}': '180 Grad',
      r'\qty{50}{\percent}': '50 Prozent',
      r'\qty{1}{\ppm}': '1 Teil pro Million',
      r'\qty{3}{\dBd}': '3 Dezibel d',
      r'\qty{10}{\dBm}': '10 Dezibel bezogen auf ein Milliwatt',
    };
    for (final entry in cases.entries) {
      expect(catalogQuantitySpeech(entry.key), entry.value, reason: entry.key);
    }
  });

  test('range options preserve bis versus und', () {
    expect(catalogQuantitySpeech(r'\qtyrange{28}{29,7}{\mega\hertz}'),
        '28 bis 29 Komma sieben Megahertz');
    expect(
        catalogQuantitySpeech(
            r'\qtyrange[range-phrase={\text{~und~}}]{1}{2}{\second}'),
        '1 und 2 Sekunden');
    expect(catalogQuantitySpeech(r'\numrange{100}{300}'), '100 bis 300');
  });

  test('VD723 is one full spoken answer without changing its source text', () {
    const raw = r'$\qtyrange{28}{29,7}{\mega\hertz}$, '
        r'$\qtyrange{144}{146}{\mega\hertz}$, '
        r'$\qtyrange{430}{440}{\mega\hertz}$';
    expect(
        catalogQuantityTextSpeech(raw),
        '28 bis 29 Komma sieben Megahertz, 144 bis 146 Megahertz, '
        '430 bis 440 Megahertz');
    expect(
        catalogQuantityTextSpeech(
            r'\underline{Nicht} mehr als~$\qty{10}{\watt}$.'),
        'Nicht mehr als 10 Watt.');
  });

  test('general formulas and malformed input are not partially reinterpreted',
      () {
    for (final raw in [
      r'U = \qty{12}{\volt}',
      r'\frac{\qty{12}{\volt}}{R}',
      r'\qty[parse-numbers = false]{10^{0,5}}{\watt}',
      r'\qty[parse-numbers = false]{-\infty}{\decibel}',
      r'\qty{1}{\unknown}',
      r'\qty{1}{\milli}',
      r'\qty{1}{\per\meter}',
      r'\qty{1}{\meter\per}',
      r'\qty{1}{\volt} + x',
      r'\qtyrange[range-phrase=invalid]{1}{2}{\meter}',
      r'\qty{1}{\volt',
      r'\qty[broken{1}{\volt}',
    ]) {
      expect(catalogQuantitySpeech(raw), isNull, reason: raw);
    }
    expect(
        catalogQuantityTextSpeech(r'$U$ liegt bei $\qty{12}{\volt}$.'), isNull);
    expect(catalogQuantityTextSpeech('Ein normaler Text.'), isNull);
  });

  test('every ordinary number and unit macro in edition 4 is supported', () {
    final catalog =
        jsonDecode(File('assets/questions4/Questions.json').readAsStringSync());
    var supported = 0;
    var deferred = 0;
    final failures = <String>[];
    for (final question in _questions(catalog)) {
      for (final key in [
        'question',
        'answer_a',
        'answer_b',
        'answer_c',
        'answer_d'
      ]) {
        final value = question[key];
        if (value is! String) continue;
        for (final macro in _quantityMacros(value)) {
          if (macro.contains('parse-numbers')) {
            deferred++;
            expect(catalogQuantitySpeech(macro), isNull);
          } else {
            final speech = catalogQuantitySpeech(macro);
            if (speech == null || speech.contains(RegExp(r'[\\{}$]'))) {
              failures.add('${question['number']} $key: $macro -> $speech');
            }
            supported++;
          }
        }
      }
    }
    expect(failures, isEmpty);
    expect(supported, 3299);
    expect(deferred, 5);
  });
}

Iterable<Map<String, dynamic>> _questions(dynamic value) sync* {
  if (value is Map<String, dynamic>) {
    if (value.containsKey('number')) yield value;
    for (final child in value.values) {
      yield* _questions(child);
    }
  } else if (value is List) {
    for (final child in value) {
      yield* _questions(child);
    }
  }
}

// Extract original macro calls, including ones nested inside a deferred formula.
Iterable<String> _quantityMacros(String input) sync* {
  for (final match
      in RegExp(r'\\(qtyrange|qty|unit|numrange|num)\b').allMatches(input)) {
    var position = match.end;
    int consume(String open, String close) {
      while (input[position].trim().isEmpty) {
        position++;
      }
      final start = position;
      if (input[position++] != open) throw FormatException(input);
      var stack = 1;
      while (stack > 0) {
        final char = input[position++];
        if (char == open) stack++;
        if (char == close) stack--;
      }
      return position - start;
    }

    if (input[position] == '[') consume('[', ']');
    final count = switch (match[1]) {
      'qtyrange' => 3,
      'qty' || 'numrange' => 2,
      _ => 1,
    };
    for (var index = 0; index < count; index++) {
      consume('{', '}');
    }
    yield input.substring(match.start, position);
  }
}
