import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hive_ce/hive.dart';

import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/custom_libs/database.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';
import 'package:fuenfzigohm/exam/exam_simulation.dart';
import 'package:fuenfzigohm/learning_state/learning_state_repository.dart';
import 'package:fuenfzigohm/screens/exam_simulation.dart';
import 'package:fuenfzigohm/screens/question.dart';
import 'package:fuenfzigohm/widgets/question_image_semantics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Box<dynamic> settings;
  late Box<dynamic> events;
  late Box<dynamic> bookmarks;
  late Map<String, Map<String, dynamic>> questions3;
  late Map<String, Map<String, dynamic>> questions4;

  setUpAll(() async {
    settings = await Hive.openBox('a11y-settings', bytes: Uint8List(0));
    events = await Hive.openBox('a11y-events', bytes: Uint8List(0));
    bookmarks = await Hive.openBox('a11y-bookmarks', bytes: Uint8List(0));
    questions3 = _questionIndex(jsonDecode(
        await rootBundle.loadString(CatalogEdition.third.questionsPath)));
    questions4 = _questionIndex(jsonDecode(
        await rootBundle.loadString(CatalogEdition.fourth.questionsPath)));
    await edition4Catalog.load();
  });
  tearDownAll(() => Hive.close());

  test('official and 50ohm ordering retain the same official image description',
      () async {
    final officialAlt = questions4['NB207']!['alt'];
    final guided = Json(await edition4Catalog.loadCourse('N'));
    final reference = guided
        .getQuestionReferences(-1)
        .singleWhere((question) => question.questionId == 'NB207');
    expect(
        guided.questionImageDescription(
            reference.chapter, reference.subchapter, reference.questionIndex),
        officialAlt);
    final direct = Json({
      'sections': [
        {
          'questions': [questions4['NB207'], questions3['NB207']]
        }
      ]
    });
    expect(direct.questionImageDescription(0, null, 0), officialAlt);
    expect(direct.questionImageDescription(0, null, 1), isNull);
  });

  test(
      'answer image IDs resolve to the original alt in both catalog structures',
      () async {
    final question = questions4['AB601']!;
    final direct = Json({
      'sections': [
        {
          'questions': [question, questions3['AB601']]
        }
      ]
    });
    final guided = Json(await edition4Catalog.loadCourse('A'));
    final ref = guided
        .getQuestionReferences(-1)
        .singleWhere((question) => question.questionId == 'AB601');
    for (final key in ['a', 'b', 'c', 'd']) {
      final image = question['picture_$key'] as String;
      expect(direct.answerImageDescription(0, null, 0, image),
          question['alt_$key']);
      expect(direct.answerImageDescription(0, null, 1, image), isNull);
      expect(
          guided.answerImageDescription(
              ref.chapter, ref.subchapter, ref.questionIndex, image),
          question['alt_$key']);
    }
    expect(direct.answerImageDescription(0, null, 0, 'missing'), isNull);
  });

  Widget training(Map<String, dynamic> question, CatalogEdition edition) =>
      DatabaseWidget(
        settings_database: settings,
        prog_database: events,
        bookmarks_database: bookmarks,
        learningStateRepository:
            LearningStateRepository(eventsBox: events, settingsBox: settings),
        child: MaterialApp(
          home: Builder(
            builder: (context) =>
                Question.single(context, question, catalogEdition: edition),
          ),
        ),
      );

  void expectDescription(WidgetTester tester, String description) {
    expect(find.bySemanticsLabel(description), findsOneWidget);
    expect(tester.getSemantics(find.byType(QuestionImageSemantics)),
        matchesSemantics(label: description, isImage: true));
    expect(find.bySemanticsLabel('Diagramm'), findsNothing);
    expect(tester.takeException(), isNull);
  }

  testWidgets('training exposes the real image alt exactly once',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final question = questions4['NB207']!;
      await tester.pumpWidget(training(question, CatalogEdition.fourth));
      await tester.pumpAndSettle();
      expectDescription(tester, question['alt'] as String);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('training uses edition 4 quantity speech without a catalog scope',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester
          .pumpWidget(training(questions4['VD723']!, CatalogEdition.fourth));
      await tester.pumpAndSettle();
      final answer = find.bySemanticsLabel(
          '28 bis 29 Komma sieben Megahertz, 144 bis 146 Megahertz, '
          '430 bis 440 Megahertz');
      expect(answer, findsOneWidget);
      expect(
          tester.getSemantics(answer),
          isSemantics(
              hasCheckedState: true, isChecked: false, hasTapAction: true));
      await tester.tap(answer);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(answer), isSemantics(isChecked: true));
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('old PNG question images announce the missing description',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester
          .pumpWidget(training(questions3['NF106']!, CatalogEdition.third));
      await tester.pumpAndSettle();
      expectDescription(
          tester, 'Abbildung zur Frage. Keine Bildbeschreibung verfügbar.');
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'NB502 speaks basic formulas only in edition 4 and stays selectable',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      const labels = [
        'I gleich U geteilt durch R',
        'R gleich U mal I',
        'R gleich I geteilt durch U',
        'I gleich R mal U',
      ];
      for (final edition in CatalogEdition.values) {
        final question = (edition == CatalogEdition.fourth
            ? questions4
            : questions3)['NB502']!;
        await tester.pumpWidget(KeyedSubtree(
            key: ValueKey(edition), child: training(question, edition)));
        await tester.pumpAndSettle();
        for (final label in labels) {
          expect(find.bySemanticsLabel(label),
              edition == CatalogEdition.fourth ? findsOneWidget : findsNothing);
        }
        if (edition == CatalogEdition.fourth) {
          final answer = find.bySemanticsLabel('R gleich I geteilt durch U');
          final node = tester.getSemantics(answer);
          expect(
              node,
              isSemantics(
                  hasCheckedState: true, isChecked: false, hasTapAction: true));
          tester.binding.renderViews.single.owner!.semanticsOwner!
              .performAction(node.id, ui.SemanticsAction.tap);
          await tester.pumpAndSettle();
          expect(tester.getSemantics(answer), isSemantics(isChecked: true));
        }
        expect(tester.takeException(), isNull);
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'AK103 reads its root and three comparison answers in German only in edition 4',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      const root = 'd gleich Wurzel aus 30 Ohm mal P Index E I R P '
          'Ende der Wurzel geteilt durch E';
      const comparison = 'd größer als Lambda geteilt durch '
          'Klammer auf 2 mal Pi Klammer zu';
      for (final edition in CatalogEdition.values) {
        final question = (edition == CatalogEdition.fourth
            ? questions4
            : questions3)['AK103']!;
        await tester.pumpWidget(KeyedSubtree(
            key: ValueKey(edition), child: training(question, edition)));
        await tester.pumpAndSettle();
        final heading = find.bySemanticsLabel(RegExp(root));
        final answers = find.bySemanticsLabel(RegExp(comparison));
        if (edition == CatalogEdition.third) {
          expect(heading, findsNothing);
          expect(answers, findsNothing);
          continue;
        }
        expect(heading, findsOneWidget);
        expect(answers, findsNWidgets(3));
        final data = tester.getSemantics(heading).getSemanticsData();
        final language = data.attributedLabel.attributes
            .whereType<ui.LocaleStringAttribute>()
            .single;
        expect(language.locale, const ui.Locale('de', 'DE'));
        expect(language.range, ui.TextRange(start: 0, end: data.label.length));
        final node = tester.getSemantics(answers.first);
        expect(
            node,
            isSemantics(
                hasCheckedState: true, isChecked: false, hasTapAction: true));
        tester.binding.renderViews.single.owner!.semanticsOwner!
            .performAction(node.id, ui.SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(
            tester.getSemantics(answers.first), isSemantics(isChecked: true));
        expect(tester.takeException(), isNull);
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'AB601 shuffled training pictures keep their alt and radio action',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final question = questions4['AB601']!;
      await tester.pumpWidget(training(question, CatalogEdition.fourth));
      await tester.pumpAndSettle();
      final images = find.byType(AnswerImageSemantics);
      expect(images, findsNWidgets(4));
      for (var index = 0; index < 4; index++) {
        await tester.ensureVisible(images.at(index));
        await tester.pumpAndSettle();
        final svg = tester.widget<SvgPicture>(find.descendant(
            of: images.at(index), matching: find.byType(SvgPicture)));
        final asset = (svg.bytesLoader as SvgAssetLoader).assetName;
        final key = ['a', 'b', 'c', 'd'].singleWhere(
            (key) => asset.endsWith('/${question['picture_$key']}.svg'));
        final alt = question['alt_$key'] as String;
        final answer = find.bySemanticsLabel(RegExp(RegExp.escape(alt)));
        expect(answer, findsOneWidget);
        final node = tester.getSemantics(answer);
        final label = node.getSemanticsData().label;
        expect(label, contains('Antwort ${index + 1} von 4'));
        expect(RegExp(RegExp.escape(alt)).allMatches(label), hasLength(1));
        expect(
            node,
            isSemantics(
                hasCheckedState: true, isChecked: false, hasTapAction: true));
      }
      final alt = question['alt_a'] as String;
      await tester.ensureVisible(find.byWidgetPredicate((widget) =>
          widget is AnswerImageSemantics && widget.description == alt));
      await tester.pumpAndSettle();
      final answer = find.bySemanticsLabel(RegExp(RegExp.escape(alt)));
      final node = tester.getSemantics(answer);
      tester.binding.renderViews.single.owner!.semanticsOwner!
          .performAction(node.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(answer), isSemantics(isChecked: true));
      expect(find.bySemanticsLabel('Diagramm'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('AB601 exam and review announce the alt of each shuffled picture',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final question = questions4['AB601']!;
      const order = [2, 0, 3, 1];
      int? selected;
      for (final reveal in [false, true]) {
        await tester.pumpWidget(MaterialApp(
          key: ValueKey(reveal),
          home: Scaffold(
            body: StatefulBuilder(
                builder: (context, update) => ExamQuestionCard(
                      question: ExamQuestionResult(
                        question: ExamCatalogQuestion(
                            id: 'AB601',
                            part: 'A',
                            category: const [],
                            data: question,
                            edition: CatalogEdition.fourth),
                        answerOrder: order,
                      ),
                      selectedAnswer: selected,
                      revealResult: reveal,
                      onSelected: reveal
                          ? null
                          : (answer) => update(() => selected = answer),
                    )),
          ),
        ));
        await tester.pumpAndSettle();
        for (var index = 0; index < 4; index++) {
          final key = ['a', 'b', 'c', 'd'][order[index]];
          final alt = question['alt_$key'] as String;
          final image = find.byWidgetPredicate((widget) =>
              widget is AnswerImageSemantics && widget.description == alt);
          await tester.scrollUntilVisible(image, 300,
              scrollable: find.byType(Scrollable).first);
          await tester.pumpAndSettle();
          final svg = tester.widget<SvgPicture>(
              find.descendant(of: image, matching: find.byType(SvgPicture)));
          expect((svg.bytesLoader as SvgAssetLoader).assetName,
              endsWith('/${question['picture_$key']}.svg'));
          final answer = find.bySemanticsLabel(alt);
          expect(answer, findsOneWidget);
          final node = tester.getSemantics(answer);
          expect(
              node,
              isSemantics(
                  hasCheckedState: true,
                  isChecked: selected == order[index],
                  hasTapAction: !reveal));
          if (!reveal && index == 1) {
            tester.binding.renderViews.single.owner!.semanticsOwner!
                .performAction(node.id, ui.SemanticsAction.tap);
            await tester.pumpAndSettle();
            expect(selected, 0);
            expect(tester.getSemantics(answer), isSemantics(isChecked: true));
          }
        }
        expect(tester.takeException(), isNull);
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('exam and review expose the description of the current image',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      for (final (id, reveal) in [('NB207', false), ('AB209', true)]) {
        final question = questions4[id]!;
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: ExamQuestionCard(
              question: ExamQuestionResult(
                question: ExamCatalogQuestion(
                  id: id,
                  part: 'N',
                  category: const [],
                  data: question,
                  edition: CatalogEdition.fourth,
                ),
                answerOrder: const [0, 1, 2, 3],
                selectedAnswer: reveal ? 0 : null,
              ),
              selectedAnswer: reveal ? 0 : null,
              revealResult: reveal,
              onSelected: reveal ? null : (_) {},
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expectDescription(tester, question['alt'] as String);
        if (id == 'AB209') {
          expect(find.bySemanticsLabel(questions4['NB207']!['alt'] as String),
              findsNothing);
        }
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('empty descriptions use the fallback without leaking SVG labels',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(MaterialApp(
        home: QuestionImageSemantics(
          description: '  ',
          child: Semantics(label: 'SVG intern', child: const SizedBox()),
        ),
      ));
      expectDescription(
          tester, 'Abbildung zur Frage. Keine Bildbeschreibung verfügbar.');
      expect(find.bySemanticsLabel('SVG intern'), findsNothing);
    } finally {
      semantics.dispose();
    }
  });
}

Map<String, Map<String, dynamic>> _questionIndex(dynamic value) {
  final result = <String, Map<String, dynamic>>{};
  void walk(dynamic value) {
    if (value is Map<String, dynamic>) {
      if (value['number'] is String) result[value['number']] = value;
      value.values.forEach(walk);
    } else if (value is List) {
      value.forEach(walk);
    }
  }

  walk(value);
  return result;
}
