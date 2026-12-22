import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';

class SettingService {
  static const String SETTINGS_WELCOME_PAGE_KEY = 'welcomePage';
  static const String SETTINGS_CLASS_KEY = 'Klasse';
  static const String SETTINGS_COURSE_ORDER_KEY = 'courseOrdering';
  static const String SETTINGS_SCREEN_READER_PDF_KEY = 'screenReaderPdf';

  final Box<dynamic> settings_database;

  SettingService({
    required this.settings_database,
  });

  bool get showWelcomeScreen =>
      settings_database.containsKey(SETTINGS_WELCOME_PAGE_KEY);

  Future<void> setShowWelcomeScreen(bool value) =>
      settings_database.put(SETTINGS_WELCOME_PAGE_KEY, value);

  Set<int> get courseClass {
    final storedCourse = settings_database.get(SETTINGS_CLASS_KEY);
    if (storedCourse is! Iterable) {
      return {};
    }
    return storedCourse.whereType<int>().toSet();
  }

  Future<void> setCourseClass(Set<int> course) async =>
      settings_database.put(SETTINGS_CLASS_KEY, [...course]);

  CatalogEdition get catalogEdition => CatalogEdition.fromStored(
      settings_database.get(CatalogEdition.settingsKey));

  Future<void> setCatalogEdition(CatalogEdition edition) =>
      settings_database.put(CatalogEdition.settingsKey, edition.number);

  bool get screenReaderPdf =>
      settings_database.get(SETTINGS_SCREEN_READER_PDF_KEY) == true;

  Future<void> setScreenReaderPdf(bool enabled) =>
      settings_database.put(SETTINGS_SCREEN_READER_PDF_KEY, enabled);

  Future<void> flush() async => settings_database.flush();
}
