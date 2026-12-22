import 'package:flutter/services.dart';

import 'question_catalog.dart';
import 'catalog_edition.dart';

/// App-wide cache of the validated, bundled sources; never performs HTTP calls.
class CatalogRepository {
  final String assetDirectory;
  final CatalogAssetLoader loadAsset;
  Future<QuestionCatalog>? _catalog;
  QuestionCatalog? _loadedCatalog;
  QuestionCatalog? get loadedCatalog => _loadedCatalog;

  CatalogRepository(
      {required this.assetDirectory, CatalogAssetLoader? loadAsset})
      : loadAsset = loadAsset ?? rootBundle.loadString;

  Future<QuestionCatalog> load() => _catalog ??= QuestionCatalog.load(
        assetDirectory: assetDirectory,
        loadAsset: loadAsset,
      ).then((catalog) => _loadedCatalog = catalog);

  Future<Map<String, dynamic>> loadCourse(String courseId) async =>
      (await load()).buildCourse(courseId);
}

final edition3Catalog = CatalogRepository(assetDirectory: 'assets/questions3');
final edition4Catalog = CatalogRepository(assetDirectory: 'assets/questions4');

CatalogRepository repositoryFor(CatalogEdition edition) =>
    edition == CatalogEdition.third ? edition3Catalog : edition4Catalog;
