import 'dart:convert';
import 'dart:io';

import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/rendering/catalog_latex.dart';
import 'package:fuenfzigohm/rendering/catalog_markup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Frozen outputs produced by executing the original 50ohm JavaScript.
  final fixture =
      jsonDecode(File('test/fixtures/catalog_latex.json').readAsStringSync())
          as Map<String, dynamic>;

  test('numbers match independently executed 50ohm formatting', () {
    for (final sample in fixture['numbers'] as List) {
      expect(formatCatalogNumber(sample['input']), sample['expected'],
          reason: sample['input']);
    }
  });

  for (final kind in ['expansions', 'aliases']) {
    test('$kind produce the same syntax tree as 50ohm expansions', () {
      for (final sample in fixture[kind] as List) {
        final actual = Math.tex(sample['input'], settings: catalogMathSettings);
        // KaTeX forms a text ligature for --; Flutter Math needs the glyph.
        final expected = Math.tex(
            (sample['expected'] as String)
                .replaceAll(r'\text{--}', r'\text{–}'),
            settings: kind == 'expansions'
                ? catalogMathSettings
                : const TexParserSettings());
        expect(actual.parseError, isNull, reason: sample['input']);
        expect(expected.parseError, isNull, reason: sample['expected']);
        expect(actual.ast!.greenRoot.toJson(), expected.ast!.greenRoot.toJson(),
            reason: sample['input']);
      }
    });
  }

  test('all formulas in both bundled catalogs parse without errors', () {
    for (final edition in [3, 4]) {
      final catalog = jsonDecode(
          File('assets/questions$edition/Questions.json').readAsStringSync());
      final failures = <String>[];
      var formulas = 0;
      for (final question in catalogQuestions(catalog)) {
        for (final field in questionFields) {
          final value = question[field];
          if (value is! String) continue;
          for (final part in splitCatalogText(value).where((p) => p.math)) {
            formulas++;
            final math = Math.tex(part.text, settings: catalogMathSettings);
            if (math.parseError != null) {
              failures.add('${question['number']} $field: ${math.parseError}');
            }
          }
        }
      }
      expect(formulas, edition == 3 ? 623 : 3753,
          reason: 'Every formula in catalog $edition was scanned');
      expect(failures, isEmpty, reason: 'Catalog $edition');
    }
  });

  test('commas remain literal without recursive expansion or added spacing',
      () {
    for (final expression in [r'1,5', r'1, 2, 3, \dots', r'\text{a,b}']) {
      final math = Math.tex(expression, settings: catalogMathSettings);
      expect(math.parseError, isNull, reason: expression);
    }
  });

  test('VD723 frequency ranges render actual en dashes', () {
    final catalog =
        jsonDecode(File('assets/questions4/Questions.json').readAsStringSync());
    final question = catalogQuestions(catalog)
        .singleWhere((question) => question['number'] == 'VD723');
    final expectedAnswers = {
      'answer_a': ['28–29,7MHz', '144–146MHz', '430–440MHz'],
      'answer_b': ['7–7,2MHz', '14–14,35MHz', '1240–1300MHz'],
    };
    for (final entry in expectedAnswers.entries) {
      final field = entry.key;
      final formulas = splitCatalogText(question[field] as String)
          .where((part) => part.math);
      expect(formulas, hasLength(3));
      final renderedSymbols = <String>[];
      for (final formula in formulas) {
        final math = Math.tex(formula.text, settings: catalogMathSettings);
        expect(math.parseError, isNull);
        renderedSymbols.add(_symbols(math.ast!.greenRoot.toJson())
            .join()
            .replaceAll(r'\u2013', '–'));
      }
      expect(renderedSymbols, entry.value);
    }
  });

  test('malformed options fail promptly instead of hanging the renderer', () {
    final math = Math.tex(r'\qty[per-mode=symbol{1}{\volt}',
        settings: catalogMathSettings);
    expect(math.parseError, isNotNull);
  });
}

Iterable<String> _symbols(dynamic value) sync* {
  if (value is Map) {
    if (value['symbol'] is String) yield value['symbol'] as String;
    for (final child in value.values) {
      yield* _symbols(child);
    }
  } else if (value is List) {
    for (final child in value) {
      yield* _symbols(child);
    }
  }
}

const questionFields = [
  'question',
  'answer_a',
  'answer_b',
  'answer_c',
  'answer_d'
];

Iterable<Map<String, dynamic>> catalogQuestions(dynamic value) sync* {
  if (value is Map<String, dynamic>) {
    if (value.containsKey('number')) yield value;
    for (final child in value.values) {
      yield* catalogQuestions(child);
    }
  } else if (value is List) {
    for (final child in value) {
      yield* catalogQuestions(child);
    }
  }
}
