import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';
import 'package:fuenfzigohm/learning_state/learning_state_repository.dart';
import 'package:fuenfzigohm/main.dart';
import 'package:fuenfzigohm/navigation/training_link_inbox.dart';
import 'package:fuenfzigohm/screens/chapterSelection.dart';
import 'package:fuenfzigohm/screens/question.dart';
import 'package:fuenfzigohm/screens/training_link.dart';
import 'package:fuenfzigohm/widgets/catalog_text.dart';

String linkTo(CatalogEdition edition, {String section = 'erste_schritte'}) =>
    'fiftyohm://train?edition=${edition.number}&course=NEA&section=$section';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Box<dynamic> settings;
  late Box<dynamic> events;
  late Box<dynamic> progress;
  late Box<dynamic> bookmarks;
  late LearningStateRepository learning;

  setUpAll(() async {
    settings = await Hive.openBox('links-settings', bytes: Uint8List(0));
    events = await Hive.openBox('links-events', bytes: Uint8List(0));
    progress = await Hive.openBox('links-progress', bytes: Uint8List(0));
    bookmarks = await Hive.openBox('links-bookmarks', bytes: Uint8List(0));
    await Future.wait([edition3Catalog.load(), edition4Catalog.load()]);
  });
  setUp(() async {
    await Future.wait([
      settings.clear(),
      events.clear(),
      progress.clear(),
      bookmarks.clear(),
    ]);
    learning =
        LearningStateRepository(eventsBox: events, settingsBox: settings);
  });
  tearDownAll(() => Hive.close());

  PocketApp app({TrainingLinkInbox? inbox}) => PocketApp(
        progDatabase: progress,
        settingsDatabase: settings,
        initialFontScale: 1,
        learningStateRepository: learning,
        bookmarksDatabase: bookmarks,
        trainingLinks: inbox,
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 1000; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      if (i >= 4 && !tester.binding.hasScheduledFrame) return;
    }
    fail('Link navigation did not settle.');
  }

  Future<void> sendLink(WidgetTester tester, String url) async {
    await tester.binding.handlePushRoute(url);
    await settle(tester);
  }

  Future<void> selectDifferentCourse(CatalogEdition linkEdition) async {
    await settings.putAll({
      'Klasse': [1],
      'welcomePage': true,
      'catalogEdition': linkEdition == CatalogEdition.fourth ? 3 : 4,
      'courseOrdering': true,
      'learningMode': 'continuous',
    });
  }

  String currentId(WidgetTester tester) => tester
      .widget<Text>(find.byWidgetPredicate((widget) =>
          widget is Text &&
          RegExp(r'^[A-Z]{2}\d{3}$').hasMatch(widget.data ?? '')))
      .data!;

  Future<void> answerCorrectly(WidgetTester tester) async {
    final question = tester.widget<Question>(find.byType(Question));
    final data = JsonWidget.of(question.context).json!;
    final answers = (data['sections'][question.chapter]['sections']
        [question.subchapter.single]['questions'] as List);
    final correct =
        answers.firstWhere((q) => q['number'] == currentId(tester))['answer_a'];
    final tile = find.byWidgetPredicate((widget) =>
        widget is RadioListTile &&
        widget.title is CatalogText &&
        (widget.title as CatalogText).data == correct);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    await tester.tap(find.text('Überprüfen'));
    await settle(tester);
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final edition in CatalogEdition.values) {
      testWidgets(
          '$platform: warm link uses ${edition.number} and saves existing progress',
          (tester) async {
        late Map<dynamic, dynamic> before;
        late List<String> ids;
        await tester.runAsync(() async {
          await selectDifferentCourse(edition);
          before = settings.toMap();
          final data = await repositoryFor(edition).loadCourse('NEA');
          ids = Json(data).getQuestionIds(0, 0).cast<String>();
          for (final id in ids) {
            for (var i = 0; i < 2; i++) {
              await learning.recordAnswer(
                  questionId: id,
                  correct: true,
                  selectedAnswerKey: 'a',
                  edition: edition);
            }
          }
        });
        await tester.pumpWidget(app());
        await settle(tester);
        expect(find.text('Gelernt: 0'), findsOneWidget);
        final oldCount = events.length;
        final oldEventIds = events.keys.toSet();
        await sendLink(tester, linkTo(edition));
        final question = tester.widget<Question>(find.byType(Question));
        expect(question.catalogEdition, edition);
        expect(question.continuousSession, isNull);
        expect(question.learningMaterialUrl,
            edition.websiteUrl('NEA_erste_schritte.html'));
        expect(ids, contains(currentId(tester)));
        final id = currentId(tester);
        await answerCorrectly(tester);
        expect(events.length, oldCount + 1);
        expect(learning.scoreForQuestion(id), 3);
        final newEventId =
            events.keys.singleWhere((key) => !oldEventIds.contains(key));
        final last = events.get(newEventId) as Map;
        expect(last['catalogVersion'], edition.eventVersion);
        expect(last['questionId'], id);
        expect(last['correct'], isTrue);
        for (final entry in before.entries)
          expect(settings.get(entry.key), entry.value);
        await tester.tap(find.byType(BackButton).last);
        await settle(tester);
        expect(find.byType(Learningmodule), findsOneWidget);
        expect(find.text('Gelernt: 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('$platform: cold link retains a normal app underneath it',
        (tester) async {
      await tester.runAsync(() => selectDifferentCourse(CatalogEdition.fourth));
      TrainingLinkInbox? inbox;
      if (platform == TargetPlatform.android) {
        tester.binding.platformDispatcher.defaultRouteNameTestValue =
            linkTo(CatalogEdition.fourth);
        addTearDown(
            tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
      } else {
        // iOS may send its navigation event before the database/PocketApp is
        // ready. The listener created at startup must retain that event.
        inbox = TrainingLinkInbox();
        addTearDown(inbox.dispose);
        await sendLink(tester, linkTo(CatalogEdition.fourth));
      }
      await tester.pumpWidget(app(inbox: inbox));
      await settle(tester);
      expect(find.byType(Question), findsOneWidget);
      expect(find.byType(TrainingLinkPage), findsOneWidget);
      await tester.tap(find.byType(BackButton).last);
      await settle(tester);
      expect(find.byType(TrainingLinkPage), findsNothing);
      expect(find.byType(Learningmodule), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('a first-time user can train and finish before onboarding',
      (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue =
        linkTo(CatalogEdition.fourth);
    addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(app());
    await settle(tester);
    late int count;
    await tester.runAsync(() async {
      count = Json(await edition4Catalog.loadCourse('NEA'))
          .getQuestionIds(0, 0)
          .length;
    });
    final answered = <String>{};
    for (var i = 0; i < count; i++) {
      answered.add(currentId(tester));
      await answerCorrectly(tester);
      await tester.tap(find.text('Weiter'));
      await settle(tester);
    }
    expect(answered, hasLength(count));
    expect(events.length, count);
    expect(find.text('Du hast die Lektion geschafft!'), findsOneWidget);
    await tester.ensureVisible(find.text('Abschließen'));
    await tester.tap(find.text('Abschließen'));
    await settle(tester);
    expect(find.text('Willkommen!'), findsOneWidget);
    expect(find.byType(Question), findsNothing);
    expect(settings.get('Klasse'), isNull);
    expect(settings.get('catalogEdition'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'another link opens its own lesson while a question is already open',
      (tester) async {
    await tester.runAsync(() => selectDifferentCourse(CatalogEdition.fourth));
    await tester.pumpWidget(app());
    await settle(tester);
    await sendLink(tester, linkTo(CatalogEdition.fourth));
    final first = currentId(tester);
    await sendLink(tester, linkTo(CatalogEdition.third, section: 'rufzeichen'));
    final question = tester.widget<Question>(find.byType(Question));
    expect(question.catalogEdition, CatalogEdition.third);
    expect(question.learningMaterialUrl,
        'https://50ohm.de/past/NEA_rufzeichen.html');
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    expect(currentId(tester), first);
    expect(events.values, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'invalid or unknown sections show a usable error without changing data',
      (tester) async {
    await tester.runAsync(() => selectDifferentCourse(CatalogEdition.fourth));
    final before = settings.toMap();
    await tester.pumpWidget(app());
    await settle(tester);
    for (final url in [
      'fiftyohm://train?edition=99&course=NEA&section=erste_schritte',
      linkTo(CatalogEdition.fourth, section: 'gibt_es_nicht'),
    ]) {
      await sendLink(tester, url);
      expect(find.byType(Question), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining(RegExp('ungültig|nicht verfügbar')),
          findsOneWidget);
      await tester.tap(find.text('Zurück'));
      await settle(tester);
    }
    expect(settings.toMap(), before);
    expect(events.values, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
