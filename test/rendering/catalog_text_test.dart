import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/rendering/catalog_markup.dart';
import 'package:fuenfzigohm/widgets/catalog_text.dart';

void main() {
  test('text commands match the 50ohm question renderer', () {
    expect(
        catalogPlainText(
            r'Nach \S~9 gilt~\dots \enquote{ja} und \underline{nicht}.'),
        'Nach §\u00a09 gilt\u00a0… „ja“ und nicht.');
    expect(catalogTextHtml(r'\underline{nicht}'), '<u>nicht</u>');
    expect(catalogTextHtml(r'\dots \dotspin \Sigma'), r'… \dotspin \Sigma');
  });

  test('all math delimiters are recognized and unmatched text stays visible',
      () {
    final parts = splitCatalogText(
        r'A $x < y$ B $$\frac{1}{2}$$ C \(z\) D \[v\] E $offen');
    expect(parts.where((p) => p.math).map((p) => p.text),
        [r'x < y', r'\frac{1}{2}', 'z', 'v']);
    expect(parts.where((p) => p.math).map((p) => p.display),
        [false, true, false, true]);
    expect(parts.last.text, r' E $offen');
    final dollars = splitCatalogText(r'Preis: \$5 und $x$');
    expect(dollars.where((p) => p.math).single.text, 'x');
    expect(catalogPlainText(dollars.first.text), r'Preis: $5 und ');
    expect(splitCatalogText(r'$\text{\$} + x$').single.text, r'\text{\$} + x');
  });

  test('nested legacy HTML retains all formatting and explicit line breaks',
      () {
    final spans = parseTextWithMath('<b>fett <i><u>alles</u></i></b><br>normal',
        const TextStyle(fontSize: 20));
    final decorated = spans.whereType<TextSpan>().firstWhere(
          (span) => span.text == 'alles',
        );
    expect(decorated.style!.fontWeight, FontWeight.bold);
    expect(decorated.style!.fontStyle, FontStyle.italic);
    expect(decorated.style!.decoration, TextDecoration.underline);
    expect(
        spans.map((span) => span.toPlainText()).join(), 'fett alles\nnormal');
  });

  testWidgets('formulas preserve literal comparisons and inherit HTML style',
      (tester) async {
    await tester.pumpWidget(_page(
        r'<b>Vergleich: $x < y$</b> und \enquote{nein}, \underline{nicht}',
        320));
    final math = tester.widget<Math>(find.byType(Math).first);
    expect(math.parseError, isNull);
    expect(math.textStyle!.fontWeight, FontWeight.bold);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inline and display formulas use the matching math style',
      (tester) async {
    await tester.pumpWidget(_page(r'$x$ und $$y$$', 320));
    expect(tester.widgetList<Math>(find.byType(Math)).map((m) => m.mathStyle),
        [MathStyle.text, MathStyle.display]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('EA110 numbers, powers, units and punctuation share a baseline',
      (tester) async {
    for (final expression in [
      r'$\qty{4200000}{\hertz}$ entspricht~\dots',
      r'$\qty{4,2e6}{\hertz}$.',
      r'$\qty{4,2e5}{\hertz}$.',
      r'$\qty{42e6}{\hertz}$.',
      r'$\qty{42e-5}{\hertz}$.',
    ]) {
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(_page(expression, 700, textScale: scale));
        final paragraph = tester
            .renderObject<RenderBox>(find.byKey(const Key('catalog-text')));
        final baseline = _globalBaseline(paragraph);
        final formulaBaselines = <double>[];
        for (final element in find.byType(Math).evaluate()) {
          final formulaBaseline =
              _globalBaseline(element.renderObject! as RenderBox);
          formulaBaselines.add(formulaBaseline);
          // Paragraphs snap inline placeholder positions to logical pixels.
          expect(formulaBaseline, closeTo(baseline, 1),
              reason: '$expression at scale $scale');
        }
        expect(formulaBaselines, isNotEmpty);
        expect(formulaBaselines,
            everyElement(closeTo(formulaBaselines.first, 0.01)),
            reason: '$expression at scale $scale');
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('catalog text matches list text and follows font scale once',
      (tester) async {
    final widths = <double>[];
    final scales = [0.8, 1.0, 1.3, 2.0];
    for (final scale in scales) {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: const Scaffold(
            body: Column(children: [
              ListTile(title: Text('Lesezeichen')),
              CatalogText(r'Wert: $\qty{4,2e6}{\hertz}$.'),
            ]),
          ),
        ),
      ));
      final listText = tester.widget<RichText>(find.descendant(
          of: find.widgetWithText(ListTile, 'Lesezeichen'),
          matching: find.byType(RichText)));
      final formula = find.byType(Math).first;
      final math = tester.widget<Math>(formula);
      expect(math.textStyle!.fontSize, listText.text.style!.fontSize);
      expect(math.textStyle!.fontSize, 16);
      widths
          .add(tester.getTopRight(formula).dx - tester.getTopLeft(formula).dx);
      expect(tester.takeException(), isNull);
    }
    for (var index = 1; index < scales.length; index++) {
      expect(widths[index] / scales[index],
          closeTo(widths.first / scales.first, 0.01));
    }
  });

  testWidgets('oversized formula fragments retain their scaled baseline',
      (tester) async {
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
          _page(r'$\qty{123456789012345}{\hertz}$', 120, textScale: scale));
      final paragraph =
          tester.renderObject<RenderBox>(find.byKey(const Key('catalog-text')));
      final formula = find.byType(Math);
      expect(formula, findsOneWidget);
      expect(_globalBaseline(tester.renderObject<RenderBox>(formula)),
          closeTo(_globalBaseline(paragraph), 1));
      expect(tester.getTopRight(formula).dx, lessThanOrEqualTo(121));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('real catalog quantities and ranges fit narrow enlarged answers',
      (tester) async {
    const examples = [
      r'$\qtyrange{28}{29,7}{\mega\hertz}$, '
          r'$\qtyrange{144}{146}{\mega\hertz}$, '
          r'$\qtyrange{430}{440}{\mega\hertz}$',
      r'zwischen~$\qtyrange[range-phrase={\text{~und~}}]'
          r'{14,199858}{14,200142}{\mega\hertz}$',
      r'Von welcher Größe ist die Kapazität \underline{nicht} abhängig?',
      r'$\qty[per-mode=symbol]{150000}{\kilo\meter\per\second}$',
      r'$U = \dfrac{\qty{10000}{\volt}}{\num{2}} = '
          r'\qty{5000}{\volt}$',
      r'$\qty{20}{\degreeCelsius}$ und $\qty{180}{\degree}$',
      r'$1, 2, 3, \dots$ und $I_{\symup{max}}$',
    ];
    for (final example in examples) {
      await tester.pumpWidget(_page(example, 240, textScale: 2));
      for (final math in tester.widgetList<Math>(find.byType(Math))) {
        expect(math.parseError, isNull, reason: example);
      }
      for (final element in find.byType(Math).evaluate()) {
        expect(
            tester.getTopRight(find.byWidget(element.widget)).dx,
            // Math glyph layout can round by a fraction of a logical pixel.
            lessThanOrEqualTo(241),
            reason: example);
      }
      expect(tester.takeException(), isNull, reason: example);
    }
  });

  testWidgets('screen readers receive rendered text instead of text commands',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_page(r'\enquote{Nein} nach \S~9~\dots', 320));
      expect(
          find.bySemanticsLabel('„Nein“ nach §\u00a09\u00a0…'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}

Widget _page(String input, double width, {double textScale = 1}) => MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Text.rich(
                  TextSpan(
                    // This key resolves to the outer paragraph, including punctuation.
                    children:
                        parseTextWithMath(input, const TextStyle(fontSize: 22)),
                  ),
                  key: const Key('catalog-text')),
            ),
          ),
        ),
      ),
    );

double _globalBaseline(RenderBox box) {
  // Inspect the completed layout outside the parent's performLayout call.
  final previous = RenderObject.debugCheckingIntrinsics;
  RenderObject.debugCheckingIntrinsics = true;
  try {
    return box
        .localToGlobal(
            Offset(0, box.getDistanceToBaseline(TextBaseline.alphabetic)!))
        .dy;
  } finally {
    RenderObject.debugCheckingIntrinsics = previous;
  }
}
