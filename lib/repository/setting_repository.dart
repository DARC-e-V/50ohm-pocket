import 'package:fuenfzigohm/repository/service/setting_service.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';

// Intermediate Layer UI <> State <> Service
class SettingRepository {
  SettingRepository({
    required this.service,
  });

  final SettingService service;

  bool get showWelcomeScreen => service.showWelcomeScreen;
  Future<void> setShowWelcomeScreen(bool value) async {
    await service.setShowWelcomeScreen(value);
    await service.flush();
  }

  Set<int> get courseClass => service.courseClass;
  CatalogEdition get catalogEdition => service.catalogEdition;
  bool get screenReaderPdf => service.screenReaderPdf;

  Future<void> setScreenReaderPdf(bool enabled) async {
    await service.setScreenReaderPdf(enabled);
    await service.flush();
  }

  Future<void> setCatalogEdition(CatalogEdition edition) async {
    // Validate the target before committing the setting. No learning data is
    // copied, deleted or migrated when switching in either direction.
    await repositoryFor(edition).load();
    await service.setCatalogEdition(edition);
    await service.flush();
  }

  Future<void> setCourseClass(Set<int> value) async {
    await service.setCourseClass(value);
    await service.flush();
  }
}
