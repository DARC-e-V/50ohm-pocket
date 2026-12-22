import 'package:html/parser.dart';

/// A formula is kept separate so HTML parsing cannot consume TeX's < or >.
class CatalogTextPart {
  final String text;
  final bool math;
  final bool display;

  const CatalogTextPart(this.text, {this.math = false, this.display = false});
}

/// Delimiters supported by 50ohm's KaTeX auto-render configuration.
List<CatalogTextPart> splitCatalogText(String input) {
  const delimiters = [
    (r'$$', r'$$', true),
    (r'$', r'$', false),
    (r'\[', r'\]', true),
    (r'\(', r'\)', false),
  ];
  final parts = <CatalogTextPart>[];
  var plainStart = 0;
  var position = 0;
  while (position < input.length) {
    var matched = false;
    if (!_escaped(input, position)) {
      for (final (open, close, display) in delimiters) {
        if (!input.startsWith(open, position)) continue;
        final start = position + open.length;
        final end = _mathEnd(input, start, close);
        if (end < 0) continue;
        if (position > plainStart) {
          parts.add(CatalogTextPart(input.substring(plainStart, position)));
        }
        parts.add(CatalogTextPart(input.substring(start, end),
            math: true, display: display));
        position = end + close.length;
        plainStart = position;
        matched = true;
        break;
      }
    }
    if (!matched) position++;
  }
  if (plainStart < input.length) {
    parts.add(CatalogTextPart(input.substring(plainStart)));
  }
  return parts;
}

int _mathEnd(String input, int start, String delimiter) {
  var braces = 0;
  for (var i = start; i < input.length; i++) {
    if (_escaped(input, i)) continue;
    if (braces == 0 && input.startsWith(delimiter, i)) return i;
    if (input[i] == '{') braces++;
    if (input[i] == '}') braces--;
  }
  return -1;
}

bool _escaped(String input, int position) {
  var backslashes = 0;
  for (var i = position - 1; i >= 0 && input[i] == r'\'; i--) {
    backslashes++;
  }
  return backslashes.isOdd;
}

/// Text constructs from renderer/latex.py and question_html_renderer.py.
/// Applied only outside formulas; edition 3's existing HTML remains supported.
String catalogTextHtml(String text) => text.replaceAllMapped(
      RegExp(r'\\enquote\{([^{}]*)\}|\\underline\{([^{}]*)\}|'
          r'\\dots(?![A-Za-z])|\\S(?![A-Za-z])|~|\\\$'),
      (match) {
        if (match[1] != null) return '„${catalogTextHtml(match[1]!)}“';
        if (match[2] != null) return '<u>${catalogTextHtml(match[2]!)}</u>';
        return switch (match[0]) {
          r'\dots' => '…',
          r'\S' => '§',
          '~' => '&#160;',
          _ => '&#36;',
        };
      },
    );

/// Join a whole spoken question/answer only if every math segment is supported.
String? catalogTextSpeech(String input, String? Function(String) describeMath) {
  final spoken = StringBuffer();
  var hasMath = false;
  for (final part in splitCatalogText(input)) {
    if (part.math) {
      final label = describeMath(part.text);
      if (label == null) return null;
      spoken.write(label);
      hasMath = true;
    } else {
      spoken.write(parseFragment(catalogTextHtml(part.text)).text ?? '');
    }
  }
  return hasMath
      ? spoken.toString().replaceAll(RegExp(r'\s+'), ' ').trim()
      : null;
}
