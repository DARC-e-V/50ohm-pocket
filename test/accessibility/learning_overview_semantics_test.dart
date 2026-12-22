import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/catalog_scope.dart';
import 'package:fuenfzigohm/constants.dart';
import 'package:fuenfzigohm/custom_libs/database.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';
import 'package:fuenfzigohm/learning_state/learning_state_repository.dart';
import 'package:fuenfzigohm/screens/chapterSelection.dart';
import 'package:fuenfzigohm/screens/question.dart';
import 'package:fuenfzigohm/widgets/chapter_heading.dart';
import 'package:fuenfzigohm/widgets/progress_overview_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Box<dynamic> settings;
  late Box<dynamic> events;
  late Box<dynamic> bookmarks;
  late LearningStateRepository learning;

  setUpAll(() async {
    settings = await Hive.openBox('overview-settings', bytes: Uint8List(0));
    events = await Hive.openBox('overview-events', bytes: Uint8List(0));
    bookmarks = await Hive.openBox('overview-bookmarks', bytes: Uint8List(0));
    await edition4Catalog.load();
  });
  setUp(() async {
    await settings.clear();
    await events.clear();
    await bookmarks.clear();
    learning =
        LearningStateRepository(eventsBox: events, settingsBox: settings);
  });
  tearDownAll(() => Hive.close());

  testWidgets('progress is one spoken summary with a separate info action',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ProgressOverviewCard(
            questionScores: [
              ...List.filled(4, 3),
              ...List.filled(18, 1),
              ...List.filled(1722, 0),
            ],
            answeredQuestions: [
              ...List.filled(22, true),
              ...List.filled(1722, false),
            ],
          ),
        ),
      ));
      const summary = 'Lernstand. Bisher wurden 0% gelernt. '
          '4 Fragen wurden gelernt, 18 sind in Arbeit und 1722 sind noch offen.';
      expect(find.bySemanticsLabel(summary), findsOneWidget);
      expect(find.bySemanticsLabel('Gelernt: 4'), findsNothing);
      expect(find.bySemanticsLabel('In Arbeit: 18'), findsNothing);
      expect(find.bySemanticsLabel('Offen: 1722'), findsNothing);
      expect(tester.getSemantics(find.byType(IconButton)),
          isSemantics(isButton: true, hasTapAction: true));
      await tester.tap(find.byTooltip('Lernstand erklären'));
      await tester.pumpAndSettle();
      expect(find.text(learningProgressExplanation), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('progress updates percentages and singular counts',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ProgressOverviewCard(
            questionScores: [3, 0, 0],
            answeredQuestions: [true, true, false],
          ),
        ),
      ));
      expect(
          find.bySemanticsLabel('Lernstand. Bisher wurden 33% gelernt. '
              '1 Frage wurde gelernt, 1 ist in Arbeit und 1 ist noch offen.'),
          findsOneWidget);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ProgressOverviewCard(
              questionScores: [3, 3, 3], answeredQuestions: [true, true, true]),
        ),
      ));
      expect(
          find.bySemanticsLabel('Lernstand. Bisher wurden 100% gelernt. '
              '3 Fragen wurden gelernt, 0 sind in Arbeit und 0 sind noch offen.'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('off-screen headings can be found and revealed by accessibility',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(accessibleNavigation: true),
          child: Scaffold(
            body: AccessibleChapterList(
              itemCount: 20,
              itemBuilder: (_, index) => ChapterHeading(
                title: 'Kapitel $index',
                questionCount: 5,
              ),
            ),
          ),
        ),
      ));
      final last =
          find.bySemanticsLabel('Kapitel: Kapitel 19', skipOffstage: false);
      expect(last, findsOneWidget);
      final node = tester.getSemantics(last);
      expect(node,
          isSemantics(isHeader: true, isButton: false, hasTapAction: false));
      expect(node.getSemanticsData().headingLevel, 2);
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scroll.position.pixels, 0);
      tester.binding.renderViews.single.owner!.semanticsOwner!
          .performAction(node.id, ui.SemanticsAction.didGainAccessibilityFocus);
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      expect(tester.getTopLeft(last).dy, greaterThanOrEqualTo(0));
      expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(600));
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('progress remains usable on a small screen with enlarged text',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Scaffold(
          body: SizedBox(
            width: 280,
            child: ProgressOverviewCard(
                questionScores: [0, 1, 3],
                answeredQuestions: [false, true, true]),
          ),
        ),
      ),
    ));
    expect(find.byTooltip('Lernstand erklären'), findsOneWidget);
    expect(find.text('33% gelernt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lesson descriptions include counts and progress and still open',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await settings.put('Klasse', [1]);
      final data = await edition4Catalog.loadCourse('N');
      final json = Json(data);
      final ids = json.getQuestionIds(0, 0);
      expect(ids, hasLength(5));
      for (final id in ids.take(2)) {
        for (var answer = 0; answer < 3; answer++) {
          await learning.recordAnswer(
              questionId: id,
              correct: true,
              selectedAnswerKey: 'a',
              edition: CatalogEdition.fourth);
        }
      }
    });
    final handle = tester.ensureSemantics();
    try {
      for (final accessibleNavigation in [false, true]) {
        await tester.pumpWidget(DatabaseWidget(
          settings_database: settings,
          prog_database: events,
          bookmarks_database: bookmarks,
          learningStateRepository: learning,
          child: CatalogScope(
            edition: CatalogEdition.fourth,
            catalog: edition4Catalog.loadedCatalog,
            child: MaterialApp(
              home: MediaQuery(
                data:
                    MediaQueryData(accessibleNavigation: accessibleNavigation),
                child: Learningmodule(),
              ),
            ),
          ),
        ));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        final heading = tester
            .getSemantics(find.bySemanticsLabel('Kapitel: Erste Schritte'));
        expect(heading, isSemantics(isHeader: true, value: '44 Fragen'));
        final listWidth =
            tester.getSize(find.byType(AccessibleChapterList)).width;
        final headingWidth =
            tester.getSize(find.byType(ChapterHeading).first).width;
        expect(headingWidth, closeTo(listWidth - 2 * std_padding, 0.01),
            reason: 'Chapters must fill the course width with accessibility '
                '$accessibleNavigation');
      }
      const label = 'Abschnitt: Der erste Schritt mit insgesamt 5 Fragen. '
          'Es wurde bereits zu 40% abgeschlossen.';
      final section = find.bySemanticsLabel(label);
      await tester.ensureVisible(section);
      await tester.pumpAndSettle();
      final node = tester.getSemantics(section);
      expect(node, isSemantics(isButton: true, hasTapAction: true));
      expect(find.bySemanticsLabel('5 Fragen'), findsNothing);
      tester.binding.renderViews.single.owner!.semanticsOwner!
          .performAction(node.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(find.byType(Question), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });
}
