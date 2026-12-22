import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive.dart';
import 'package:pdfx/pdfx.dart';
import 'package:fuenfzigohm/helpers/native_pdf_support.dart';
import 'package:fuenfzigohm/repository/service/setting_service.dart';
import 'package:fuenfzigohm/repository/setting_repository.dart';
import 'package:fuenfzigohm/screens/pdfViewer.dart';
import 'package:fuenfzigohm/widgets/native_pdf_reader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final opened = <Map<dynamic, dynamic>>[];
  final nativeMethods = <String>[];
  final channels = <MethodChannel>[];
  var supported = true;
  var externalFails = false;
  var openFails = false;
  Completer<Map<String, int>>? pendingOpen;
  late Box<dynamic> settings;
  late SettingRepository repository;

  setUpAll(() async {
    settings = await Hive.openBox('pdf-viewer-settings', bytes: Uint8List(0));
    repository =
        SettingRepository(service: SettingService(settings_database: settings));
  });
  tearDownAll(() => settings.close());

  setUp(() async {
    await settings.clear();
    await settings.put(SettingService.SETTINGS_SCREEN_READER_PDF_KEY, true);
    supported = true;
    externalFails = false;
    openFails = false;
    pendingOpen = null;
    opened.clear();
    nativeMethods.clear();
    messenger.setMockMethodCallHandler(NativePdfSupport.channel, (call) async {
      switch (call.method) {
        case 'isSupported':
          return supported;
        case 'prepareAsset':
          expect(call.arguments, 'assets/pdf/Hilfsmittel_12062024.pdf');
          return '/cache/native-pdf/Hilfsmittel_12062024.pdf';
        case 'openExternally':
          if (externalFails) throw PlatformException(code: 'no_pdf_app');
          nativeMethods.add('external');
          return null;
        default:
          throw StateError(call.method);
      }
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async {
      if (call.method == 'create') {
        final args = call.arguments as Map;
        final channel = MethodChannel('${args['viewType']}/${args['id']}');
        channels.add(channel);
        messenger.setMockMethodCallHandler(channel, (call) async {
          nativeMethods.add(call.method);
          switch (call.method) {
            case 'open':
              opened.add(call.arguments as Map);
              if (openFails) throw PlatformException(code: 'open_failed');
              return pendingOpen == null
                  ? {
                      'pagesCount': 3,
                      'page': (call.arguments as Map)['initialPage']
                    }
                  : pendingOpen!.future;
            case 'goToPage':
              return call.arguments as int;
            case 'setAppearance':
            case 'dispose':
              return null;
            default:
              throw StateError(call.method);
          }
        });
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(NativePdfSupport.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    for (final channel in channels)
      messenger.setMockMethodCallHandler(channel, null);
    channels.clear();
  });

  Widget viewer({int initialPage = 1}) => MaterialApp(
        theme: ThemeData.dark(),
        home: RepositoryProvider.value(
          value: repository,
          child: PdfViewer(initialPage, 'assets/pdf/Hilfsmittel_12062024.pdf',
              'Hilfsmittel'),
        ),
      );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
        '$platform uses normal vertical scrolling by default and after disabling',
        (tester) async {
      for (final value in [null, false]) {
        if (value == null) {
          await settings.delete(SettingService.SETTINGS_SCREEN_READER_PDF_KEY);
        } else {
          await settings.put(
              SettingService.SETTINGS_SCREEN_READER_PDF_KEY, value);
        }
        await tester.pumpWidget(viewer(initialPage: 2));
        await tester.pumpAndSettle();
        final standard = tester.widget<PdfViewPinch>(find.byType(PdfViewPinch));
        expect(standard.scrollDirection, Axis.vertical);
        expect(standard.controller.initialPage, 2);
        expect(find.byType(NativePdfReader), findsNothing);
        expect(opened, isEmpty);
        expect(find.byTooltip('Vorherige Seite'), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }, variant: TargetPlatformVariant.only(platform));

    testWidgets(
        '$platform opens the native reader, navigates pages and disposes it',
        (tester) async {
      await tester.pumpWidget(viewer(initialPage: 2));
      await tester.pumpAndSettle();
      expect(opened.single, {
        'path': '/cache/native-pdf/Hilfsmittel_12062024.pdf',
        'initialPage': 2,
        'darkMode': true
      });
      expect(find.text('Seite 2 von 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Nächste Seite'));
      await tester.pumpAndSettle();
      expect(find.text('Seite 3 von 3'), findsOneWidget);
      expect(
          tester
              .widget<IconButton>(find.byWidgetPredicate(
                  (w) => w is IconButton && w.tooltip == 'Nächste Seite'))
              .onPressed,
          isNull);
      await tester.tap(find.byTooltip('Vorherige Seite'));
      await tester.pumpAndSettle();
      expect(find.text('Seite 2 von 3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(
          nativeMethods.where((method) => method == 'dispose'), hasLength(1));
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets(
      'older Android devices can open the same offline PDF in another reader',
      (tester) async {
    supported = false;
    await tester.pumpWidget(viewer());
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'In PDF-App öffnen'));
    await tester.pumpAndSettle();
    expect(nativeMethods, contains('external'));
    externalFails = true;
    await tester.tap(find.widgetWithText(FilledButton, 'In PDF-App öffnen'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Bitte installiere eine PDF-App'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
      'failed native documents offer a retry instead of an endless spinner',
      (tester) async {
    openFails = true;
    await tester.pumpWidget(viewer());
    await tester.pumpAndSettle();
    expect(find.text('Die Hilfsmittel konnten nicht angezeigt werden.'),
        findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    openFails = false;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();
    expect(find.text('Seite 1 von 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('closing while PDFKit loads does not update a disposed widget',
      (tester) async {
    pendingOpen = Completer<Map<String, int>>();
    await tester.pumpWidget(viewer());
    for (var i = 0; i < 5; i++) await tester.pump();
    expect(opened, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    pendingOpen!.complete({'pagesCount': 3, 'page': 1});
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
