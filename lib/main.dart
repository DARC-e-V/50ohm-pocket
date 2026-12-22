import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/catalog_scope.dart';
import 'package:fuenfzigohm/custom_libs/database.dart';
import 'package:fuenfzigohm/helpers/app_bloc_observer.dart';
import 'package:fuenfzigohm/helpers/native_pdf_licenses.dart';
import 'package:fuenfzigohm/repository/service/setting_service.dart';
import 'package:fuenfzigohm/repository/setting_repository.dart';
import 'package:fuenfzigohm/screens/aboutApp.dart';
import 'package:fuenfzigohm/screens/chapterSelection.dart';
import 'package:fuenfzigohm/helpers/packagesListing.dart';
import 'package:fuenfzigohm/helpers/questionsLicenseNotice.dart';
import 'package:fuenfzigohm/learning_state/learning_state_repository.dart';
import 'package:fuenfzigohm/navigation/app_route_observer.dart';
import 'package:fuenfzigohm/navigation/training_link_inbox.dart';
import 'package:fuenfzigohm/screens/training_link.dart';
import 'package:fuenfzigohm/style/style.dart';
import 'package:fuenfzigohm/ui/welcome/pages/welcome.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final trainingLinks = TrainingLinkInbox();
  registerNativePdfLicenses();
  Bloc.observer = AppBlocObserver();
  runApp(
    FutureBuilder(
      future: Database().load(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final data = snapshot.data as List;
          final progressDatabase = data[0] as Box;
          final settingsDatabase = data[1] as Box;
          final learningStateRepository = data[2] as LearningStateRepository;
          final bookmarksDatabase = data[3] as Box;
          final initialFontScale =
              (settingsDatabase.get("fontScale") as num?)?.toDouble() ?? 1.0;

          return PocketApp(
            progDatabase: progressDatabase,
            settingsDatabase: settingsDatabase,
            learningStateRepository: learningStateRepository,
            initialFontScale: initialFontScale,
            bookmarksDatabase: bookmarksDatabase,
            trainingLinks: trainingLinks,
          );
        }
        if (snapshot.hasError) {
          debugPrint('App startup failed: ${snapshot.error}');
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text("Die App konnte nicht gestartet werden."),
              ),
            ),
          );
        }
        return Center(child: CircularProgressIndicator());
      },
    ),
  );
}

class PocketApp extends StatefulWidget {
  final Box progDatabase;
  final Box settingsDatabase;
  final double initialFontScale;
  final LearningStateRepository learningStateRepository;
  final Box bookmarksDatabase;
  final TrainingLinkInbox? trainingLinks;

  const PocketApp({
    super.key,
    required this.progDatabase,
    required this.settingsDatabase,
    required this.initialFontScale,
    required this.learningStateRepository,
    required this.bookmarksDatabase,
    this.trainingLinks,
  });

  @override
  State<PocketApp> createState() => _PocketAppState();
}

class _PocketAppState extends State<PocketApp> {
  late final ValueNotifier<double> _fontScaleNotifier;
  late final ValueNotifier<ThemeMode> _themeModeNotifier;
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final TrainingLinkInbox _trainingLinks;
  bool _linkScheduled = false;

  @override
  void initState() {
    super.initState();
    _trainingLinks = widget.trainingLinks ?? TrainingLinkInbox();
    _trainingLinks.addListener(_scheduleTrainingLink);
    _scheduleTrainingLink();
    _fontScaleNotifier = ValueNotifier<double>(widget.initialFontScale);
    final savedThemeMode =
        widget.settingsDatabase.get("themeMode") as String? ?? "system";
    _themeModeNotifier =
        ValueNotifier<ThemeMode>(_stringToThemeMode(savedThemeMode));
  }

  ThemeMode _stringToThemeMode(String value) {
    switch (value) {
      case "light":
        return ThemeMode.light;
      case "dark":
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return "light";
      case ThemeMode.dark:
        return "dark";
      case ThemeMode.system:
        return "system";
    }
  }

  @override
  void dispose() {
    _trainingLinks.removeListener(_scheduleTrainingLink);
    if (widget.trainingLinks == null) _trainingLinks.dispose();
    _fontScaleNotifier.dispose();
    _themeModeNotifier.dispose();
    super.dispose();
  }

  void _scheduleTrainingLink() {
    if (_linkScheduled) return;
    _linkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _linkScheduled = false;
      if (!mounted) return;
      final url = _trainingLinks.takePending();
      if (url != null) _navigatorKey.currentState!.pushNamed(url);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _updateFontScale(double scale) {
    if (_fontScaleNotifier.value == scale) {
      return;
    }

    _fontScaleNotifier.value = scale;
    widget.settingsDatabase.put("fontScale", scale);
  }

  void _updateThemeMode(ThemeMode mode) {
    if (_themeModeNotifier.value == mode) {
      return;
    }

    _themeModeNotifier.value = mode;
    widget.settingsDatabase.put("themeMode", _themeModeToString(mode));
  }

  Map<String, WidgetBuilder> get _routes => {
        '/': (context) => const Welcome(),
        '/learn': (context) => Learningmodule(),
        '/welcome': (context) => const Welcome(),
        '/appPackages': (context) => OssLicensesPage(),
        '/questionsLicenseNotice': (context) => QuestionsLicensePage(),
        '/aboutApp': (context) => AboutAppPage(),
      };

  Route<dynamic> _generateRoute(RouteSettings settings) => MaterialPageRoute(
        settings: settings,
        builder: (_) => TrainingLinkPage(url: settings.name ?? ''),
      );

  List<Route<dynamic>> _initialRoutes(String name) {
    return [
      MaterialPageRoute(
        settings: const RouteSettings(name: '/'),
        builder: (_) => const Welcome(),
      ),
      // Android delivers a cold-start URI as the initial route. Keep the
      // normal app underneath it so Back and lesson completion work normally.
      if (name != '/')
        if (_routes[name] case final builder?)
          MaterialPageRoute(
              settings: RouteSettings(name: name), builder: builder)
        else
          _generateRoute(RouteSettings(name: name)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AppSettingsScope(
      fontScaleNotifier: _fontScaleNotifier,
      onFontScaleChanged: _updateFontScale,
      themeModeNotifier: _themeModeNotifier,
      onThemeModeChanged: _updateThemeMode,
      child: DatabaseWidget(
        prog_database: widget.progDatabase,
        settings_database: widget.settingsDatabase,
        learningStateRepository: widget.learningStateRepository,
        bookmarks_database: widget.bookmarksDatabase,
        child: RepositoryProvider(
          create: (_) => SettingRepository(
            service: SettingService(
              settings_database: widget.settingsDatabase,
            ),
          ),
          child: ValueListenableBuilder<Box>(
            valueListenable: widget.settingsDatabase.listenable(
              keys: [CatalogEdition.settingsKey],
            ),
            builder: (context, settings, child) {
              final edition = CatalogEdition.fromStored(
                settings.get(CatalogEdition.settingsKey),
              );
              return CatalogScope(
                edition: edition,
                catalog: repositoryFor(edition).loadedCatalog,
                child: child!,
              );
            },
            child: ValueListenableBuilder<double>(
              valueListenable: _fontScaleNotifier,
              builder: (context, fontScale, _) {
                return ValueListenableBuilder<ThemeMode>(
                  valueListenable: _themeModeNotifier,
                  builder: (context, themeMode, _) {
                    return MaterialApp(
                      navigatorKey: _navigatorKey,
                      theme: lightmode(),
                      darkTheme: darkmode(),
                      themeMode: themeMode,
                      title: '50ohm-pocket',
                      locale: const Locale('de', 'DE'),
                      localizationsDelegates: const [
                        GlobalMaterialLocalizations.delegate,
                        GlobalWidgetsLocalizations.delegate,
                        GlobalCupertinoLocalizations.delegate,
                      ],
                      supportedLocales: const [
                        Locale('de', 'DE'),
                      ],
                      routes: _routes,
                      onGenerateRoute: _generateRoute,
                      onGenerateInitialRoutes: _initialRoutes,
                      navigatorObservers: [appRouteObserver],
                      builder: (context, child) {
                        final mediaQuery = MediaQuery.of(context);
                        return MediaQuery(
                          data: mediaQuery.copyWith(
                            textScaler: TextScaler.linear(fontScale),
                          ),
                          child: child ?? const SizedBox.shrink(),
                        );
                      },
                      debugShowCheckedModeBanner: false,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class AppSettingsScope extends InheritedWidget {
  final ValueNotifier<double> fontScaleNotifier;
  final void Function(double scale) onFontScaleChanged;
  final ValueNotifier<ThemeMode> themeModeNotifier;
  final void Function(ThemeMode mode) onThemeModeChanged;

  const AppSettingsScope({
    super.key,
    required this.fontScaleNotifier,
    required this.onFontScaleChanged,
    required this.themeModeNotifier,
    required this.onThemeModeChanged,
    required super.child,
  });

  static AppSettingsScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppSettingsScope>()!;

  double get fontScale => fontScaleNotifier.value;
  ThemeMode get themeMode => themeModeNotifier.value;

  @override
  bool updateShouldNotify(AppSettingsScope oldWidget) {
    return fontScaleNotifier != oldWidget.fontScaleNotifier ||
        themeModeNotifier != oldWidget.themeModeNotifier;
  }
}
