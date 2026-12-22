import 'package:flutter_math_fork/flutter_math.dart';
// The macro types used by the public TexParserSettings are not re-exported.
import 'package:flutter_math_fork/src/parser/tex/macro_expander.dart';
import 'package:flutter_math_fork/src/parser/tex/macros.dart';

/// Catalog macros adapted from DARC-e-V/50ohm, assets/latex.js (AGPL-3.0).
/// Keep these rules aligned with the website, rather than rewriting the assets.
final catalogMathSettings = TexParserSettings(macros: {
  for (final entry in _unitMacros.entries)
    entry.key: MacroDefinition.fromString(entry.value),
  ',': MacroDefinition.fromCtxString(
      (context) => context.future().text == ' ' ? r'{\char`,}' : r'\char`,'),
  r'\num': MacroDefinition.fromCtxString(
      (context) => formatCatalogNumber(_arguments(context, 1).single)),
  r'\numrange': MacroDefinition.fromCtxString((context) {
    final phrase = _rangePhrase(context);
    final args = _arguments(context, 2);
    return '${formatCatalogNumber(args[0])}$phrase'
        '${formatCatalogNumber(args[1])}';
  }),
  r'\qty': MacroDefinition.fromCtxString((context) {
    _unitOptions(context);
    final args = _arguments(context, 2);
    return '${formatCatalogNumber(args[0])}${_quantityUnit(args[1])}';
  }),
  r'\qtyrange': MacroDefinition.fromCtxString((context) {
    final phrase = _rangePhrase(context);
    final args = _arguments(context, 3);
    return '${formatCatalogNumber(args[0])}$phrase'
        '${formatCatalogNumber(args[1])}${_quantityUnit(args[2])}';
  }),
  r'\unit': MacroDefinition.fromCtxString((context) {
    _unitOptions(context);
    return '{\\mathrm{${_arguments(context, 1).single}}}';
  }),
});

List<String> _arguments(MacroContext context, int count) => context
    .consumeArgs(count)
    .map((tokens) => tokens.reversed.map((token) => token.text).join())
    .toList(growable: false);

String _quantityUnit(String unit) =>
    '${unit.startsWith(r'\degree') ? '' : r'\,'}\\mathrm{$unit}';

String _unitOptions(MacroContext context) {
  context.consumeSpaces();
  if (context.future().text != '[') return '';
  context.popToken();
  final options = StringBuffer();
  var braces = 0;
  while (true) {
    final token = context.popToken().text;
    if (token == 'EOF') {
      throw ParseException('Unclosed catalog unit options');
    }
    if (token == ']' && braces == 0) return options.toString();
    if (token == '{') braces++;
    if (token == '}') braces--;
    options.write(token);
  }
}

String _rangePhrase(MacroContext context) {
  final options = _unitOptions(context);
  final equals = options.indexOf('=');
  return equals >= 0 && options.substring(0, equals).trim() == 'range-phrase'
      ? options.substring(equals + 1).trim()
      // Flutter Math does not form TeX's -- ligature inside \text.
      : r'\,\text{–}\,';
}

/// Same grouping, signs and exponent handling as 50ohm's formatThousands.
String formatCatalogNumber(String input) {
  var value = input.trim();
  var exponent = '';
  final expMatch = RegExp(r'[eE]([+-]?\d+)$').firstMatch(value);
  if (expMatch != null) {
    final exp = int.parse(expMatch[1]!);
    if (exp != 0) exponent = '\\cdot 10^{$exp}';
    value = value.substring(0, expMatch.start);
  }
  var sign = '';
  final pm = RegExp(r'^(?:\\\\pm|\\pm)\s*').firstMatch(value);
  if (pm != null) {
    sign = r'\pm';
    value = value.substring(pm.end);
  } else if (value.startsWith('+') || value.startsWith('-')) {
    sign = value[0];
    value = value.substring(1);
  }
  var integer = value;
  var separator = '';
  var fraction = '';
  final decimal = RegExp(r'([.,])(\d+)$').firstMatch(value);
  if (decimal != null) {
    integer = value.substring(0, decimal.start);
    separator = decimal[1]!;
    fraction = decimal[2]!;
  }
  if (integer.length >= 5) {
    integer = integer.replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), r'\,');
  }
  if (fraction.length >= 4) {
    fraction = fraction.replaceAllMapped(
        RegExp(r'(\d{3})(?=\d)'), (match) => '${match[1]}\\,');
  }
  return '$sign$integer$separator$fraction$exponent';
}

const _unitMacros = {
  r'\symup': r'\text{#1}',
  r'\squared': r'{^{2}}',
  r'\cubed': r'{^{3}}',
  r'\per': '/',
  r'\percent': r'\%',
  r'\ppm': r'\text{ppm}',
  r'\tera': r'\text{T}',
  r'\giga': r'\text{G}',
  r'\mega': r'\text{M}',
  r'\kilo': r'\text{k}',
  r'\dezi': r'\text{d}',
  r'\centi': r'\text{c}',
  r'\milli': r'\text{m}',
  r'\micro': r'\text{μ}',
  r'\nano': r'\text{n}',
  r'\pico': r'\text{p}',
  r'\kilogram': r'\text{kg}',
  r'\gram': r'\text{g}',
  r'\meter': r'\text{m}',
  r'\second': r'\text{s}',
  r'\hour': r'\text{h}',
  r'\ampere': r'\text{A}',
  r'\kelvin': r'\text{K}',
  r'\mol': r'\text{mol}',
  r'\bel': r'\text{B}',
  r'\dezibel': r'\text{dB}',
  r'\decibel': r'\text{dB}',
  r'\dB': r'\text{dB}',
  r'\dBm': r'\text{dBm}',
  r'\dBu': r'\text{dBu}',
  r'\dBV': r'\text{dB}\volt',
  r'\dBuV': r'\text{dB}\micro\volt',
  r'\dBW': r'\text{dBW}',
  r'\dBi': r'\text{dBi}',
  r'\dBd': r'\text{dBd}',
  r'\dBc': r'\text{dBc}',
  r'\candela': r'\text{cd}',
  r'\newton': r'\text{N}',
  r'\hertz': r'\text{Hz}',
  r'\pascal': r'\text{Pa}',
  r'\volt': r'\text{V}',
  r'\watt': r'\text{W}',
  r'\joule': r'\text{J}',
  r'\henry': r'\text{H}',
  r'\farad': r'\text{F}',
  r'\coulomb': r'\text{C}',
  r'\ohm': r'\Omega',
  r'\Ohm': r'\Omega',
  r'\weber': r'\text{Wb}',
  r'\tesla': r'\text{T}',
  r'\bit': r'\text{Bit}',
  r'\baud': r'\text{Bd}',
  r'\sample': r'\text{S}',
  r'\degreeCelsius': r'\,\degree\text{C}',
  r'\liter': r'\text{l}',
  r'\oszidiv': r'\text{div}',
  r'\sps': r'\text{sps}',
  r'\pps': r'\text{pps}',
};
