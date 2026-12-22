import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_scope.dart';
import 'package:fuenfzigohm/exam/exam_simulation.dart';
import 'package:fuenfzigohm/screens/exam_simulation.dart';
import 'package:fuenfzigohm/widgets/catalog_text.dart';

const _raw = r'$\qtyrange{28}{29,7}{\mega\hertz}$, '
    r'$\qtyrange{144}{146}{\mega\hertz}$, '
    r'$\qtyrange{430}{440}{\mega\hertz}$';
const _spoken = '28 bis 29 Komma sieben Megahertz, 144 bis 146 Megahertz, '
    '430 bis 440 Megahertz';

void main() {
  testWidgets('speech is only enabled for the source edition 4',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      for (final (scope, explicit, spoken) in [
        (CatalogEdition.third, null, false),
        (CatalogEdition.fourth, null, true),
        (CatalogEdition.fourth, CatalogEdition.third, false),
        (CatalogEdition.third, CatalogEdition.fourth, true),
      ]) {
        await tester.pumpWidget(MaterialApp(
          home: CatalogScope(
            edition: scope,
            catalog: null,
            child: Scaffold(body: CatalogText(_raw, edition: explicit)),
          ),
        ));
        expect(find.bySemanticsLabel(_spoken),
            spoken ? findsOneWidget : findsNothing);
        expect(find.byType(Math), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    } finally {
      handle.dispose();
    }
  });

  testWidgets('speech labels leave formula size, scale and baselines unchanged',
      (tester) async {
    for (final raw in [
      _raw,
      r'$d = \frac{\sqrt{\qty{30}{\ohm} \cdot P_{\symup{EIRP}}}}{E}$',
      r'$d > \frac{\lambda}{2 \cdot \pi}$',
    ]) {
      for (final scale in [1.0, 1.3]) {
        List<Rect>? original;
        for (final edition in CatalogEdition.values) {
          await tester.pumpWidget(MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SizedBox(
                    width: 300, child: CatalogText(raw, edition: edition)),
              ),
            ),
          ));
          final rectangles = [
            tester.getRect(find.byType(CatalogText)),
            for (final element in find.byType(Math).evaluate())
              tester.getRect(find.byWidget(element.widget)),
          ];
          if (original == null) {
            original = rectangles;
          } else {
            expect(rectangles, original, reason: 'Font scale $scale');
          }
          expect(tester.takeException(), isNull);
        }
      }
    }
  });

  testWidgets('known quantities remain spoken next to unknown notation',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: CatalogText(r'$\int U$ liegt bei $\qty{12}{\volt}$.',
              edition: CatalogEdition.fourth),
        ),
      ));
      expect(find.bySemanticsLabel(RegExp('12 Volt')), findsOneWidget);
      expect(find.byType(Math), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
      'AK103 exam and review use source edition German speech and retain selection',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      final raw = jsonDecode(
          File('assets/questions4/Questions.json').readAsStringSync());
      final question = buildExamCatalog(raw, edition: CatalogEdition.fourth)
          .singleWhere((question) => question.id == 'AK103');
      int? selected;
      for (final reveal in [false, true]) {
        await tester.pumpWidget(MaterialApp(
          key: ValueKey(reveal),
          home: CatalogScope(
            edition: CatalogEdition.third,
            catalog: null,
            child: Scaffold(
                body: StatefulBuilder(
              builder: (context, update) => ExamQuestionCard(
                question: ExamQuestionResult(
                    question: question, answerOrder: const [2, 0, 3, 1]),
                selectedAnswer: selected,
                revealResult: reveal,
                onSelected:
                    reveal ? null : (answer) => update(() => selected = answer),
              ),
            )),
          ),
        ));
        await tester.pumpAndSettle();
        expect(
            find.bySemanticsLabel(
                RegExp('Wurzel aus 30 Ohm mal P Index E I R P')),
            findsOneWidget);
        for (final (key, index) in [('c', 2), ('a', 0), ('d', 3)]) {
          final text = find.byWidgetPredicate((widget) =>
              widget is CatalogText &&
              widget.data == question.data['answer_$key']);
          await tester.ensureVisible(text);
          await tester.pumpAndSettle();
          final answer = find
              .ancestor(of: text, matching: find.byType(MergeSemantics))
              .first;
          final node = tester.getSemantics(answer);
          expect(
              node.label,
              contains(
                  'd größer als Lambda geteilt durch Klammer auf 2 mal Pi Klammer zu'));
          expect(
              node,
              isSemantics(
                  hasCheckedState: true,
                  isChecked: selected == index,
                  hasTapAction: !reveal));
          final locales = node
              .getSemanticsData()
              .attributedLabel
              .attributes
              .whereType<ui.LocaleStringAttribute>();
          expect(locales, isNotEmpty);
          expect(locales.every((a) => a.locale == const ui.Locale('de', 'DE')),
              isTrue);
          if (!reveal && index == 2) {
            tester.binding.renderViews.single.owner!.semanticsOwner!
                .performAction(node.id, ui.SemanticsAction.tap);
            await tester.pumpAndSettle();
            expect(selected, 2);
            expect(tester.getSemantics(answer), isSemantics(isChecked: true));
          }
        }
        expect(tester.takeException(), isNull);
      }
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
      'shuffled exam answers retain one spoken label and radio selection',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      final raw = jsonDecode(
          File('assets/questions4/Questions.json').readAsStringSync());
      final question = buildExamCatalog(raw, edition: CatalogEdition.fourth)
          .singleWhere((question) => question.id == 'VD723');
      int? selected;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(builder: (context, update) {
            return ExamQuestionCard(
              question: ExamQuestionResult(
                  question: question, answerOrder: const [2, 0, 3, 1]),
              selectedAnswer: selected,
              onSelected: (answer) => update(() => selected = answer),
            );
          }),
        ),
      ));
      await tester.pumpAndSettle();
      final answer = find.bySemanticsLabel(_spoken);
      expect(answer, findsOneWidget);
      final node = tester.getSemantics(answer);
      expect(
          node,
          isSemantics(
              hasCheckedState: true, isChecked: false, hasTapAction: true));
      tester.binding.renderViews.single.owner!.semanticsOwner!
          .performAction(node.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(selected, 0);
      expect(find.bySemanticsLabel(_spoken), findsOneWidget);
      expect(tester.getSemantics(answer),
          isSemantics(hasCheckedState: true, isChecked: true));
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });
}
