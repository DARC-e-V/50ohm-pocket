import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart';

import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_scope.dart';
import 'package:fuenfzigohm/rendering/catalog_latex.dart';
import 'package:fuenfzigohm/rendering/catalog_markup.dart';
import 'package:fuenfzigohm/rendering/catalog_math_speech.dart';

/// Normal body text, shared by training and exam questions and answers.
class CatalogText extends StatelessWidget {
  final String data;
  final Color? color;
  final CatalogEdition? edition;

  const CatalogText(this.data, {super.key, this.color, this.edition});

  @override
  Widget build(BuildContext context) {
    final style =
        (Theme.of(context).textTheme.bodyLarge ?? const TextStyle(fontSize: 16))
            .copyWith(color: color);
    final speakMath =
        (edition ?? CatalogScope.editionOf(context)) == CatalogEdition.fourth;
    final speech = speakMath ? catalogMathTextSpeech(data) : null;
    final text = Text.rich(
      TextSpan(
          children: parseTextWithMath(data, style,
              speakMath: speakMath && speech == null)),
      style: style,
      textAlign: TextAlign.left,
    );
    return speech == null ? text : _spokenMath(speech, text);
  }
}

List<InlineSpan> parseTextWithMath(String input, TextStyle style,
    {bool speakMath = false}) {
  final formulas = <CatalogTextPart>[];
  final html = StringBuffer();
  for (final part in splitCatalogText(input)) {
    if (part.math) {
      html.write(
          '<catalog-math data-index="${formulas.length}"></catalog-math>');
      formulas.add(part);
    } else {
      html.write(catalogTextHtml(part.text));
    }
  }
  return _spans(parseFragment(html.toString()).nodes, style, formulas,
      speakMath: speakMath);
}

String catalogPlainText(String input) =>
    parseFragment(catalogTextHtml(input)).text ?? input;

List<InlineSpan> _spans(
    List<dom.Node> nodes, TextStyle style, List<CatalogTextPart> formulas,
    {bool speakMath = false}) {
  final result = <InlineSpan>[];
  for (final node in nodes) {
    if (node is dom.Text) {
      if (node.text.isNotEmpty) {
        result.add(TextSpan(text: node.text, style: style));
      }
    } else if (node is dom.Element) {
      if (node.localName == 'catalog-math') {
        final index = int.tryParse(node.attributes['data-index'] ?? '');
        if (index == null || index < 0 || index >= formulas.length) continue;
        final formula = formulas[index];
        Widget child = _BreakableMath(
            expression: formula.text,
            display: formula.display,
            textStyle: style);
        final speech = speakMath ? catalogMathSpeech(formula.text) : null;
        if (speech != null) {
          child = _spokenMath(speech, child);
        }
        result.add(WidgetSpan(
          style: style,
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: child,
        ));
      } else if (node.localName == 'br') {
        result.add(TextSpan(text: '\n', style: style));
      } else {
        final nextStyle = switch (node.localName) {
          'b' || 'strong' => style.copyWith(fontWeight: FontWeight.bold),
          'i' || 'em' => style.copyWith(fontStyle: FontStyle.italic),
          'u' || 'ins' => style.copyWith(
                decoration: TextDecoration.combine([
              if (style.decoration != null) style.decoration!,
              TextDecoration.underline,
            ])),
          _ => style,
        };
        result.addAll(
            _spans(node.nodes, nextStyle, formulas, speakMath: speakMath));
      }
    }
  }
  return result;
}

Widget _spokenMath(String speech, Widget child) => Semantics(
      attributedLabel: AttributedString(speech, attributes: [
        ui.LocaleStringAttribute(
          range: ui.TextRange(start: 0, end: speech.length),
          locale: const ui.Locale('de', 'DE'),
        ),
      ]),
      excludeSemantics: true,
      child: child,
    );

class _BreakableMath extends StatelessWidget {
  final String expression;
  final bool display;
  final TextStyle textStyle;

  const _BreakableMath({
    required this.expression,
    required this.display,
    required this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final parts = Math.tex(
      expression,
      settings: catalogMathSettings,
      mathStyle: display ? MathStyle.display : MathStyle.text,
      textStyle: textStyle,
      // The enclosing WidgetSpan applies the user's font scale already.
      textScaleFactor: 1,
    ).texBreak().parts;

    return LayoutBuilder(builder: (context, constraints) {
      // A paragraph aligns every fragment on its mathematical baseline and
      // still permits line breaks between fragments. Wrap centers their boxes,
      // which shifts numbers next to powers, fractions and units vertically.
      return Text.rich(
        TextSpan(
          style: textStyle,
          children: parts.map((part) {
            return WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: constraints.hasBoundedWidth
                  ? ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: constraints.maxWidth),
                      child: _BaselineScaleDown(child: part),
                    )
                  : part,
            );
          }).toList(growable: false),
        ),
        textScaler: TextScaler.noScaling,
        textWidthBasis: TextWidthBasis.longestLine,
      );
    });
  }
}

/// FittedBox scales paint, but reports its child's unscaled baseline. Keep
/// oversized, unbreakable fragments aligned with their smaller neighbours.
class _BaselineScaleDown extends SingleChildRenderObjectWidget {
  const _BaselineScaleDown({required super.child});

  @override
  RenderFittedBox createRenderObject(BuildContext context) =>
      _RenderBaselineScaleDown();
}

class _RenderBaselineScaleDown extends RenderFittedBox {
  _RenderBaselineScaleDown()
      : super(fit: BoxFit.scaleDown, alignment: Alignment.topLeft);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final child = this.child;
    if (child == null) return null;
    final distance = child.getDistanceToActualBaseline(baseline);
    if (distance == null || child.size.isEmpty) return distance;
    final fitted = applyBoxFit(BoxFit.scaleDown, child.size, size);
    return distance * fitted.destination.height / fitted.source.height;
  }
}
