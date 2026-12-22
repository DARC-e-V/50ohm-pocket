import 'catalog_markup.dart';

/// A whole question/answer label is safe only when every math segment is a
/// supported number or quantity. General formulas keep their existing output.
String? catalogQuantityTextSpeech(String input) =>
    catalogTextSpeech(input, catalogQuantitySpeech);

/// Understand the catalog's siunitx macros before visual expansion discards
/// unit names. Return null for anything outside this deliberately small scope.
String? catalogQuantitySpeech(String expression) {
  try {
    final number = _numberSpeech(expression);
    if (number != null) return number;
    final reader = _Reader(expression);
    final command = reader.command();
    final options = reader.optional();
    if (options.contains('parse-numbers')) return null;
    final range = command == 'qtyrange' || command == 'numrange';
    final phrase = _rangePhrase(options, range);
    if (phrase == null) return null;

    final count = switch (command) {
      'qty' || 'numrange' => 2,
      'qtyrange' => 3,
      'num' || 'unit' => 1,
      _ => throw const FormatException('Not a quantity macro'),
    };
    final args = List.generate(count, (_) => reader.group());
    if (!reader.finished) return null;
    if (command == 'unit') return _unitSpeech(args.single, singular: true);

    final first = _numberSpeech(args.first);
    if (first == null) return null;
    final last = range ? _numberSpeech(args[1]) : null;
    if (range && last == null) return null;
    final numbers = range ? '$first $phrase $last' : first;
    if (command == 'num' || command == 'numrange') return numbers;
    final singular = _isOne(args.first) && (!range || _isOne(args[1]));
    final unit = _unitSpeech(args.last, singular: singular);
    return unit == null ? null : '$numbers $unit';
  } on FormatException {
    return null;
  }
}

/// Preserve unit names inside larger formulas before the visual macros turn
/// them into glyphs. Balanced arguments keep nested powers and roots intact.
/// [describeNumber] handles the deliberately unformatted quantities, such as
/// 10^{0,5} Watt and minus infinity Dezibel.
String? catalogMathWithSpokenQuantities(
    String input, String? Function(String) describeNumber) {
  final result = StringBuffer();
  var end = 0;
  final macros = RegExp(r'\\(?:qtyrange|numrange|qty|unit|num)(?![A-Za-z])');
  for (final match in macros.allMatches(input)) {
    if (match.start < end) continue;
    try {
      final reader = _Reader(input)..position = match.start;
      final command = reader.command();
      final options = reader.optional();
      final count = switch (command) {
        'qtyrange' => 3,
        'qty' || 'numrange' => 2,
        _ => 1,
      };
      final args = List.generate(count, (_) => reader.group());
      var speech =
          catalogQuantitySpeech(input.substring(match.start, reader.position));
      if (speech == null &&
          command == 'qty' &&
          options.replaceAll(RegExp(r'\s+'), '') == 'parse-numbers=false') {
        final number = describeNumber(args.first);
        final unit = _unitSpeech(args.last, singular: _isOne(args.first));
        if (number != null && unit != null) speech = '$number $unit';
      }
      if (speech == null) return null;
      result.write(input.substring(end, match.start));
      result.write('\\text{$speech}');
      end = reader.position;
    } on FormatException {
      return null;
    }
  }
  result.write(input.substring(end));
  return result.toString();
}

String? _rangePhrase(String options, bool range) {
  final compact = options.replaceAll(RegExp(r'\s+'), '');
  if (compact.isEmpty || compact == 'per-mode=symbol') return 'bis';
  if (range && compact == r'range-phrase={\text{~und~}}') return 'und';
  return null;
}

String? _numberSpeech(String raw) {
  final value = raw.trim();
  final uncertainty = value.split(RegExp(r'\s*\\pm\s*'));
  if (uncertainty.length == 2 && uncertainty.first.isNotEmpty) {
    final first = _numberSpeech(uncertainty.first);
    final last = _numberSpeech(uncertainty.last);
    return first == null || last == null ? null : '$first plus minus $last';
  }
  final match = RegExp(r'^([+-]|\\pm)?\s*(\d+)(?:[.,](\d+))?'
          r'(?:[eE]([+-]?\d+))?$')
      .firstMatch(value);
  if (match == null) return null;
  final sign = switch (match[1]) {
    '-' => 'minus ',
    '+' => 'plus ',
    r'\pm' => 'plus minus ',
    _ => '',
  };
  final integer = match[2]!;
  // Spell decimal digits individually, including leading and trailing zeros.
  final fraction = match[3] == null
      ? ''
      : ' Komma ${match[3]!.split('').map((d) => _digits[int.parse(d)]).join(' ')}';
  final exponent = match[4] == null ? 0 : int.parse(match[4]!);
  return '$sign$integer$fraction'
      '${exponent == 0 ? '' : ' mal 10 hoch ${exponent < 0 ? 'minus ' : ''}${exponent.abs()}'}';
}

bool _isOne(String input) =>
    double.tryParse(input.trim().replaceAll(',', '.'))?.abs() == 1;

const _digits = [
  'null',
  'eins',
  'zwei',
  'drei',
  'vier',
  'fünf',
  'sechs',
  'sieben',
  'acht',
  'neun'
];

String? _unitSpeech(String input, {required bool singular}) {
  final reader = _Reader(input);
  final numerator = <String>[];
  final denominator = <String>[];
  var current = numerator;
  while (!reader.finished) {
    final command = reader.command();
    if (command == 'per') {
      if (current == denominator || numerator.isEmpty) return null;
      current = denominator;
    } else {
      current.add(command);
    }
  }
  if (current == denominator && denominator.isEmpty) return null;
  final first = _unitProduct(numerator, singular: singular);
  if (first == null) return null;
  if (denominator.isEmpty) return first;
  final last = _unitProduct(denominator, singular: true);
  return last == null ? null : '$first pro $last';
}

String? _unitProduct(List<String> tokens, {required bool singular}) {
  if (tokens.isEmpty) return null;
  var index = 0;
  var prefix = '';
  if (_prefixes.containsKey(tokens.first)) {
    prefix = _prefixes[tokens.first]!;
    index++;
  }
  final rest = tokens.skip(index).join(' ');
  final compound = switch (rest) {
    'ampere hour' => singular ? 'Amperestunde' : 'Amperestunden',
    'ampere second' => singular ? 'Amperesekunde' : 'Amperesekunden',
    'watt hour' => singular ? 'Wattstunde' : 'Wattstunden',
    'volt ampere' => 'Voltampere',
    'decibel micro volt' => 'Dezibel Mikrovolt',
    'meter squared' => 'Quadratmeter',
    'meter cubed' => 'Kubikmeter',
    'second squared' =>
      singular ? 'Sekunde zum Quadrat' : 'Sekunden zum Quadrat',
    _ => null,
  };
  if (compound != null) {
    if (rest.startsWith('meter ')) {
      final power = rest.endsWith('squared') ? 'Quadrat' : 'Kubik';
      return '$power${prefix.toLowerCase()}meter';
    }
    return _prefixed(prefix, compound);
  }
  if (tokens.length != index + 1) return null;
  final unit = tokens[index];
  final name = switch (unit) {
    'second' => singular ? 'Sekunde' : 'Sekunden',
    'hour' => singular ? 'Stunde' : 'Stunden',
    'sample' => singular ? 'Sample' : 'Samples',
    'ppm' => singular ? 'Teil pro Million' : 'Teile pro Million',
    _ => _units[unit],
  };
  return name == null ? null : _prefixed(prefix, name);
}

String _prefixed(String prefix, String unit) => prefix.isEmpty
    ? unit
    : '$prefix${unit[0].toLowerCase()}${unit.substring(1)}';

const _prefixes = {
  'tera': 'Tera',
  'giga': 'Giga',
  'mega': 'Mega',
  'kilo': 'Kilo',
  'dezi': 'Dezi',
  'centi': 'Zenti',
  'milli': 'Milli',
  'micro': 'Mikro',
  'nano': 'Nano',
  'pico': 'Piko',
};

const _units = {
  'kilogram': 'Kilogramm', 'gram': 'Gramm', 'meter': 'Meter',
  'ampere': 'Ampere', 'kelvin': 'Kelvin', 'mol': 'Mol',
  'bel': 'Bel', 'dezibel': 'Dezibel', 'decibel': 'Dezibel', 'dB': 'Dezibel',
  'dBm': 'Dezibel bezogen auf ein Milliwatt',
  'dBW': 'Dezibel bezogen auf ein Watt',
  'dBu': 'Dezibel u', 'dBV': 'Dezibel Volt', 'dBuV': 'Dezibel Mikrovolt',
  // Retain the reference suffix rather than adding explanatory hints to answers.
  'dBi': 'Dezibel i', 'dBd': 'Dezibel d', 'dBc': 'Dezibel c',
  'candela': 'Candela', 'newton': 'Newton', 'hertz': 'Hertz',
  'pascal': 'Pascal', 'volt': 'Volt', 'watt': 'Watt', 'joule': 'Joule',
  'henry': 'Henry', 'farad': 'Farad', 'coulomb': 'Coulomb',
  'ohm': 'Ohm', 'Ohm': 'Ohm', 'weber': 'Weber', 'tesla': 'Tesla',
  'bit': 'Bit', 'baud': 'Baud', 'degree': 'Grad',
  'degreeCelsius': 'Grad Celsius', 'liter': 'Liter', 'oszidiv': 'Divisionen',
  'sps': 'Samples pro Sekunde', 'pps': 'Impulse pro Sekunde',
  'percent': 'Prozent', 'ppm': 'Teile pro Million',
};

/// Balanced arguments are necessary for range-phrase={\text{~und~}}. A plain
/// regex replacement would also consume neighbouring units or partial formulas.
class _Reader {
  final String input;
  int position = 0;

  _Reader(this.input);

  void _spaces() {
    while (position < input.length && input[position].trim().isEmpty) {
      position++;
    }
  }

  bool get finished {
    _spaces();
    return position == input.length;
  }

  String command() {
    _spaces();
    final match = RegExp(r'\\([a-zA-Z]+)').matchAsPrefix(input, position);
    if (match == null) throw const FormatException('Expected a unit macro');
    position = match.end;
    return match[1]!;
  }

  String optional() {
    _spaces();
    return position < input.length && input[position] == '['
        ? group('[', ']')
        : '';
  }

  String group([String open = '{', String close = '}']) {
    _spaces();
    if (position == input.length || input[position] != open) {
      throw const FormatException('Expected a macro argument');
    }
    final start = ++position;
    var depth = 1;
    var braces = 0;
    while (position < input.length) {
      final char = input[position++];
      if (char == r'\') {
        if (position < input.length) position++;
        continue;
      }
      if (open == '[') {
        if (char == '{') braces++;
        if (char == '}') braces--;
      }
      if (char == open && braces == 0) depth++;
      if (char == close && braces == 0 && --depth == 0) {
        return input.substring(start, position - 1);
      }
    }
    throw const FormatException('Unclosed macro argument');
  }
}
