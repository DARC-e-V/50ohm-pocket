import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/custom_libs/solution_index.dart';
import 'package:fuenfzigohm/exam/exam_simulation.dart';
import 'package:fuenfzigohm/learning_state/learning_state_repository.dart';
import 'package:fuenfzigohm/main.dart';
import 'package:fuenfzigohm/repository/service/setting_service.dart';
import 'package:fuenfzigohm/repository/setting_repository.dart';
import 'package:fuenfzigohm/widgets/catalog_selection.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Box<dynamic> settings;
  late Box<dynamic> events;
  late Box<dynamic> progress;
  late Box<dynamic> bookmarks;
  late LearningStateRepository learning;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('catalog-selection-');
    Hive.init(directory.path);
    // Widget tests use Hive's memory backend so their fake clock does not
    // retain filesystem locks after a test. Persistence is tested below.
    settings = await Hive.openBox('settings', bytes: Uint8List(0));
    events = await Hive.openBox('events', bytes: Uint8List(0));
    progress = await Hive.openBox('progress', bytes: Uint8List(0));
    bookmarks = await Hive.openBox('bookmarks', bytes: Uint8List(0));
    await Future.wait([edition3Catalog.load(), edition4Catalog.load()]);
  });
  setUp(() async {
    await Future.wait([
      settings.clear(),
      events.clear(),
      progress.clear(),
      bookmarks.clear()
    ]);
    learning =
        LearningStateRepository(eventsBox: events, settingsBox: settings);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  PocketApp app() => PocketApp(
        progDatabase: progress,
        settingsDatabase: settings,
        learningStateRepository: learning,
        initialFontScale: 1,
        bookmarksDatabase: bookmarks,
      );

  Future<void> settle(WidgetTester tester) async {
    // Alternate widget frames and real I/O. Awaiting a Hive flush while the
    // widget clock is suspended can deadlock its queued completion callbacks.
    for (var i = 0; i < 1000; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      if (i >= 4 && !tester.binding.hasScheduledFrame) return;
    }
    fail('The catalog navigation did not settle.');
  }

  Future<void> menu(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Menü öffnen'));
    await settle(tester);
    await tester.tap(find.text(title));
    await settle(tester);
  }

  Future<void> changeEdition(WidgetTester tester, int number) async {
    await menu(tester, 'Einstellungen');
    await tester.tap(find.text('Fragenkatalog').first);
    await settle(tester);
    await tester.ensureVisible(find.byKey(ValueKey('catalog-$number')));
    await tester.tap(find.byKey(ValueKey('catalog-$number')));
    await tester.pump();
    await tester.ensureVisible(find.text('Übernehmen'));
    await tester.tap(find.text('Übernehmen'));
    await settle(tester);
    expect(find.text('$number. Auflage'), findsWidgets);
    expect(tester.takeException(), isNull);
  }

  test(
      'PDF mode defaults off and persists in both directions without changing other settings',
      () async {
    final otherSettings = {
      'Klasse': [1, 2],
      'catalogEdition': 4,
      'courseOrdering': false
    };
    var box = await Hive.openBox('persisted-pdf-settings');
    await box.putAll(otherSettings);
    expect(SettingService(settings_database: box).screenReaderPdf, isFalse);
    for (final enabled in [true, false]) {
      await SettingRepository(service: SettingService(settings_database: box))
          .setScreenReaderPdf(enabled);
      await box.close();
      box = await Hive.openBox('persisted-pdf-settings');
      expect(SettingService(settings_database: box).screenReaderPdf, enabled);
      for (final entry in otherSettings.entries)
        expect(box.get(entry.key), entry.value);
    }
    await box.close();
  });

  for (final (platform, title) in [
    (TargetPlatform.iOS, 'VoiceOver-PDF-Modus'),
    (TargetPlatform.android, 'TalkBack-PDF-Modus'),
  ]) {
    testWidgets(
        '$title can be toggled before the danger zone and restored on restart',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await settings.put('Klasse', [1]);
        await settings.put('welcomePage', true);
        await tester.pumpWidget(app());
        await settle(tester);
        await menu(tester, 'Einstellungen');
        final toggle = find.byKey(const ValueKey('screen-reader-pdf'));
        await tester.scrollUntilVisible(find.text('Danger Zone'), 250,
            scrollable: find.byType(Scrollable).first);
        await settle(tester);
        expect(find.text(title), findsOneWidget);
        expect(tester.widget<SettingsTile>(toggle).initialValue, isFalse);
        expect(tester.getTopLeft(toggle).dy,
            lessThan(tester.getTopLeft(find.text('Danger Zone')).dy));
        for (final enabled in [true, false, true]) {
          final node = tester.getSemantics(
              find.bySemanticsLabel(RegExp(RegExp.escape(title))));
          final data = node.getSemanticsData();
          expect(data.hasFlag(ui.SemanticsFlag.hasToggledState), isTrue);
          expect(data.hasFlag(ui.SemanticsFlag.isToggled), !enabled);
          expect(data.hasAction(ui.SemanticsAction.tap), isTrue);
          tester.binding.pipelineOwner.semanticsOwner!
              .performAction(node.id, ui.SemanticsAction.tap);
          await settle(tester);
          expect(settings.get(SettingService.SETTINGS_SCREEN_READER_PDF_KEY),
              enabled);
          expect(tester.widget<SettingsTile>(toggle).initialValue, enabled);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app());
        await settle(tester);
        await menu(tester, 'Einstellungen');
        await tester.scrollUntilVisible(toggle, 250,
            scrollable: find.byType(Scrollable).first);
        await settle(tester);
        expect(tester.widget<SettingsTile>(toggle).initialValue, isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    }, variant: TargetPlatformVariant.only(platform));
  }

  test(
      'existing installations default to 3 and both choices persist without changing learning data',
      () async {
    final service = SettingService(settings_database: settings);
    final repository = SettingRepository(service: service);
    expect(repository.catalogEdition, CatalogEdition.third);
    await settings.put('Klasse', [1, 2]);
    await settings.put('courseOrdering', false);
    await learning.recordAnswer(
        questionId: 'AD325', correct: true, selectedAnswerKey: 'a');
    final oldEvents = events.toMap();
    for (final edition in [
      CatalogEdition.fourth,
      CatalogEdition.third,
      CatalogEdition.fourth
    ]) {
      await repository.setCatalogEdition(edition);
      expect(repository.catalogEdition, edition);
      expect(settings.get(CatalogEdition.settingsKey), edition.number);
      expect(settings.get('Klasse'), [1, 2]);
      expect(settings.get('courseOrdering'), false);
      expect(events.toMap(), oldEvents);
      expect(learning.scoreForQuestion('AD325'), 1);
    }
    var persisted = await Hive.openBox('persisted-settings');
    await SettingRepository(
            service: SettingService(settings_database: persisted))
        .setCatalogEdition(CatalogEdition.fourth);
    await persisted.close();
    persisted = await Hive.openBox('persisted-settings');
    expect(SettingService(settings_database: persisted).catalogEdition,
        CatalogEdition.fourth);
    await persisted.close();
  });

  test('EI303 and AI307 share scores in both directions without copying events',
      () async {
    await learning.recordAnswer(
        questionId: 'EI303', correct: true, selectedAnswerKey: 'a');
    expect(learning.scoreForQuestion('AI307'), 1);
    expect(learning.hasAnsweredQuestion('AI307'), isTrue);
    await learning.recordAnswer(
        questionId: 'AI307',
        correct: true,
        selectedAnswerKey: 'a',
        edition: CatalogEdition.fourth);
    expect(learning.scoreForQuestion('EI303'), 2);
    expect(learning.scoreForQuestion('AI307'), 2);
    expect(events.length, 2);
    expect({
      for (final event in events.values)
        event['questionId']: event['catalogVersion']
    }, {
      'EI303': 'afu-2024-03',
      'AI307': 'afu-2026-12',
    });
    learning.rebuildProjection();
    expect(learning.scoresForQuestions(['EI303', 'AI307']), [2, 2]);
    expect(learning.answeredForQuestions(['EI303', 'AI307']), [true, true]);
  });

  test('exam questions retain their source edition when the setting changes',
      () async {
    final raw = jsonDecode(
            await rootBundle.loadString(CatalogEdition.fourth.questionsPath))
        as Map<String, dynamic>;
    final questions = buildExamCatalog(raw, edition: CatalogEdition.fourth);
    expect(questions, hasLength(1744));
    expect(questions.every((q) => q.edition == CatalogEdition.fourth), isTrue);
    await settings.put(CatalogEdition.settingsKey, 3);
    final question = questions.first;
    final event = await learning.recordAnswer(
        questionId: question.id,
        correct: true,
        selectedAnswerKey: 'a',
        edition: question.edition,
        source: 'exam');
    expect(event.catalogVersion, CatalogEdition.fourth.eventVersion);
    expect(SolutionIndex.urlFor('AB101', edition: CatalogEdition.third),
        'https://50ohm.de/past/AB101.html');
    expect(SolutionIndex.urlFor('AB101', edition: CatalogEdition.fourth),
        'https://50ohm.de/AB101.html');
  });

  testWidgets(
      'onboarding explains the boundary and permits going back and changing the choice',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app());
    await settle(tester);
    await tester.tap(find.text('Start'));
    await settle(tester);
    expect(find.text('Wann planst du deine Prüfung?'), findsOneWidget);
    expect(find.textContaining('31. März 2027'), findsWidgets);
    expect(find.textContaining('1. April 2027'), findsWidgets);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Weiter'))
            .onPressed,
        isNull);

    const choices = [4, 3, 4];
    for (var index = 0; index < choices.length; index++) {
      final number = choices[index];
      await tester.ensureVisible(find.byKey(ValueKey('catalog-$number')));
      await tester.tap(find.byKey(ValueKey('catalog-$number')));
      await tester.pump();
      await tester.ensureVisible(find.text('Weiter'));
      await tester.tap(find.text('Weiter'));
      await settle(tester);
      expect(settings.get(CatalogEdition.settingsKey), number);
      expect(find.text('Gesamtkurse'), findsOneWidget);
      if (index < choices.length - 1) {
        await tester.ensureVisible(find.text('Zurück'));
        await tester.tap(find.text('Zurück'));
        await settle(tester);
      }
    }
    await tester.ensureVisible(find.text('N'));
    await tester.tap(find.text('N'));
    await settle(tester);
    expect(find.text('4. Auflage'), findsWidgets);
    expect(settings.get('Klasse'), [1]);
    expect(settings.get('welcomePage'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'settings switch 3 to 4 to 3 preserves progress and restores removed bookmarks',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await settings.put('Klasse', [1]);
      await settings.put('welcomePage', true);
      await bookmarks.put('bookmarks', ['EI303', 'VE519', 'NA103']);
      await learning.recordAnswer(
          questionId: 'EI303', correct: true, selectedAnswerKey: 'a');
      await learning.recordAnswer(
          questionId: 'AD325', correct: true, selectedAnswerKey: 'a');
    });
    final before = events.toMap();
    await tester.pumpWidget(app());
    await settle(tester);
    expect(find.text('3. Auflage'), findsWidgets);
    await changeEdition(tester, 4);
    await menu(tester, 'Gemerkte Fragen');
    expect(find.text('AI307'), findsOneWidget);
    expect(find.text('EI303'), findsNothing);
    expect(find.text('VE519'), findsNothing);
    expect(bookmarks.get('bookmarks'), ['EI303', 'VE519', 'NA103']);
    Navigator.of(tester.element(find.text('AI307'))).pop();
    await settle(tester);
    await changeEdition(tester, 3);
    await menu(tester, 'Gemerkte Fragen');
    expect(find.text('EI303'), findsOneWidget);
    expect(find.text('VE519'), findsOneWidget);
    expect(events.toMap(), before);
    expect(learning.scoreForQuestion('AI307'), 1);
    expect(learning.scoreForQuestion('AD325'), 1);
    expect(settings.get('Klasse'), [1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'official ordering and question search follow both catalog switches',
      (tester) async {
    await settings.put('Klasse', [1, 2, 3]);
    await settings.put('welcomePage', true);
    await settings.put('courseOrdering', false);
    await tester.pumpWidget(app());
    await settle(tester);
    for (final number in [4, 3]) {
      await changeEdition(tester, number);
      expect(settings.get('courseOrdering'), false);
      expect(settings.get('Klasse'), [1, 2, 3]);
      await menu(tester, 'Frage suchen');
      final expectedId = number == 4 ? 'AI307' : 'EI303';
      final absentId = number == 4 ? 'EI303' : 'AI307';
      final field = find.byKey(const Key('question-search-field'));
      await tester.enterText(field, expectedId);
      await settle(tester);
      expect(find.widgetWithText(ListTile, expectedId), findsOneWidget);
      await tester.enterText(field, absentId);
      await settle(tester);
      expect(find.widgetWithText(ListTile, absentId), findsNothing);
      Navigator.of(tester.element(field)).pop();
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'edition 4 is restored on restart and changing catalog can be cancelled',
      (tester) async {
    await tester.runAsync(() async {
      await settings.put('Klasse', [1]);
      await settings.put('welcomePage', true);
      await settings.put(CatalogEdition.settingsKey, 4);
    });
    await tester.pumpWidget(app());
    await settle(tester);
    expect(find.text('4. Auflage'), findsWidgets);
    await menu(tester, 'Einstellungen');
    await tester.tap(find.text('Fragenkatalog').first);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('catalog-3')));
    await tester.pump();
    await tester.ensureVisible(find.text('Abbrechen'));
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(settings.get(CatalogEdition.settingsKey), 4);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    await settle(tester);
    expect(find.text('4. Auflage'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'catalog information remains usable on a small screen with large text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    CatalogEdition? selected;
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Scaffold(
          body: SafeArea(
              child: CatalogSelection(
        onboarding: true,
        onSelected: (edition) => selected = edition,
        onBack: () {},
      ))),
    )));
    await tester.ensureVisible(find.byKey(const ValueKey('catalog-4')));
    await tester.tap(find.byKey(const ValueKey('catalog-4')));
    await tester.pump();
    await tester.ensureVisible(find.text('Weiter'));
    await tester.tap(find.text('Weiter'));
    expect(selected, CatalogEdition.fourth);
    expect(tester.takeException(), isNull);
  });
}
