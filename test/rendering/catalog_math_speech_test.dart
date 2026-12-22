import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/exam/exam_simulation.dart';
import 'package:fuenfzigohm/rendering/catalog_markup.dart';
import 'package:fuenfzigohm/rendering/catalog_math_speech.dart';

void main() {
  test('NB502 speaks all answers exactly as written, including wrong answers',
      () {
    final catalog =
        jsonDecode(File('assets/questions4/Questions.json').readAsStringSync());
    final question = buildExamCatalog(catalog)
        .singleWhere((question) => question.id == 'NB502')
        .data;
    const expected = {
      'answer_a': 'I gleich U geteilt durch R',
      'answer_b': 'R gleich U mal I',
      'answer_c': 'R gleich I geteilt durch U',
      'answer_d': 'I gleich R mal U',
    };
    for (final entry in expected.entries) {
      expect(catalogMathTextSpeech(question[entry.key] as String), entry.value);
    }
  });

  test('simple operators and fractions respect order and grouping', () {
    const cases = {
      r'R = \frac{I}{U}': 'R gleich I geteilt durch U',
      r'R = U \cdot I': 'R gleich U mal I',
      r'I = \tfrac{U}{R}': 'I gleich U geteilt durch R',
      r'P = U \times I': 'P gleich U mal I',
      r'U / R': 'U geteilt durch R',
      r'12 \div 3': '12 geteilt durch 3',
      r'\frac{120}{2,5}': '120 geteilt durch 2 Komma fünf',
      r'\frac{U\cdot I}{R}': 'Klammer auf U mal I Klammer zu geteilt durch R',
      r'\frac{U}{\frac{I}{R}}':
          'U geteilt durch Klammer auf I geteilt durch R Klammer zu',
    };
    for (final entry in cases.entries) {
      expect(catalogMathSpeech(entry.key), entry.value, reason: entry.key);
    }
  });

  test(
      'roots, powers, indices, comparisons and embedded quantities keep meaning',
      () {
    const cases = {
      r'\sqrt{P} \cdot R': 'Wurzel aus P Ende der Wurzel mal R',
      r'\sqrt{P \cdot R}': 'Wurzel aus P mal R Ende der Wurzel',
      r'\frac{\sqrt{P}}{R}': 'Wurzel aus P Ende der Wurzel geteilt durch R',
      r'\sqrt{\frac{P}{R}}': 'Wurzel aus P geteilt durch R Ende der Wurzel',
      r'R = U^2': 'R gleich U hoch 2',
      r'10^{0,5}': '10 hoch 0 Komma fünf',
      r'42\cdot10^{-5}': '42 mal 10 hoch minus 5',
      r'\qty[parse-numbers = false]{10^2}{\watt}': '10 hoch 2 Watt',
      r'\qty[parse-numbers = false]{-\infty}{\decibel}':
          'minus unendlich Dezibel',
      r'U_{\symup{eff}} = \qty{12}{\volt}': 'U Index eff gleich 12 Volt',
      r'P_{\symup{Sender}}': 'P Index Sender',
      r'R_{\symup{DS}\text{(on)}}': 'R Index D S Klammer auf on Klammer zu',
      r'f_\mathrm{oF2}': 'f Index o F 2',
      r'P_{\symup{EIRP}}': 'P Index E I R P',
      r'R_L \ll R_i': 'R Index L viel kleiner als R Index i',
      r'R_L \gg R_i': 'R Index L viel größer als R Index i',
      r'|Z| = \qty{50}{\ohm}': 'Betrag von Z Ende des Betrags gleich 50 Ohm',
      r'< \qty{1}{\ohm}': 'kleiner als 1 Ohm',
      r'\tan\delta': 'Tangens von Delta Ende des Funktionsarguments',
      r'\cos\varphi': 'Kosinus von Phi Ende des Funktionsarguments',
      r'3\pi': '3 mal Pi',
      r'\mathrm{j}X': 'j mal X',
      r'R = IU': 'R gleich I mal U',
      r'1, 2, 3, \dots': '1, 2, 3, und so weiter',
      r'\text{Grundfrequenz}\cdot 2': 'Grundfrequenz mal 2',
      r'\frac{U^2}{P};\quad R=\frac{P}{I^2}':
          'U hoch 2 geteilt durch P Semikolon R gleich P geteilt durch I hoch 2',
      r'\dfrac{\pi}{3}; \qty{270}{\degree}':
          'Pi geteilt durch 3 Semikolon 270 Grad',
      r'P_{\symup{ERP}}=(P_{\symup{Sender}}-P_{\symup{Verluste}})\cdot G_{\symup{Antenne}}':
          'P Index E R P gleich Klammer auf P Index Sender minus P Index Verluste Klammer zu mal G Index Antenne',
    };
    for (final entry in cases.entries) {
      expect(catalogMathSpeech(entry.key), entry.value, reason: entry.key);
    }
  });

  test('AK103 reads the entire root numerator and the entire 2 pi denominator',
      () {
    final catalog =
        jsonDecode(File('assets/questions4/Questions.json').readAsStringSync());
    final question =
        buildExamCatalog(catalog).singleWhere((q) => q.id == 'AK103').data;
    final formula =
        splitCatalogText(question['question']).singleWhere((part) => part.math);
    expect(catalogMathSpeech(formula.text),
        'd gleich Wurzel aus 30 Ohm mal P Index E I R P Ende der Wurzel geteilt durch E');
    for (final key in ['a', 'c', 'd']) {
      final formula = splitCatalogText(question['answer_$key'])
          .singleWhere((part) => part.math);
      expect(catalogMathSpeech(formula.text),
          'd größer als Lambda geteilt durch Klammer auf 2 mal Pi Klammer zu');
      expect(catalogMathTextSpeech(question['answer_$key']), isNotNull);
    }
  });

  test('every edition 4 formula has speech without raw TeX or Greek glyphs',
      () {
    final catalog =
        jsonDecode(File('assets/questions4/Questions.json').readAsStringSync());
    var count = 0;
    for (final question in buildExamCatalog(catalog)) {
      for (final field in [
        'question',
        'answer_a',
        'answer_b',
        'answer_c',
        'answer_d'
      ]) {
        final value = question.data[field];
        if (value is! String) continue;
        final formulas = splitCatalogText(value).where((part) => part.math);
        for (final formula in formulas) {
          final speech = catalogMathSpeech(formula.text);
          final reason = '${question.id} $field: ${formula.text}';
          expect(speech, isNotNull, reason: reason);
          expect(speech, isNotEmpty, reason: reason);
          expect(speech, isNot(matches(RegExp(r'[\\{}\u0370-\u03ff]'))),
              reason: reason);
          count++;
        }
        if (formulas.isNotEmpty) {
          expect(catalogMathTextSpeech(value), isNotNull,
              reason: '${question.id} $field');
        }
      }
    }
    expect(count, 3753);
  });

  test(
      'quantity speech is retained and unknown or malformed notation is not guessed',
      () {
    expect(catalogMathTextSpeech(r'$U$ liegt bei $\qty{12}{\volt}$.'),
        'U liegt bei 12 Volt.');
    for (final expression in [
      r'\unknown{x}',
      r'\int_0^1 x',
      r'\begin{matrix}1&2\end{matrix}',
      r'R = )',
      r'\sqrt{',
      r'\qty[unknown=true]{12}{\volt}',
      r'R =',
      r'\frac{U}',
    ]) {
      expect(catalogMathSpeech(expression), isNull, reason: expression);
    }
  });
}
