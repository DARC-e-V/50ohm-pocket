import 'package:flutter/services.dart';

import 'question_catalog.dart';

/// App-wide cache of the validated, bundled sources; never performs HTTP calls.
class CatalogRepository {
  final String assetDirectory;
  final CatalogAssetLoader loadAsset;
  Future<QuestionCatalog>? _catalog;

  CatalogRepository(
      {required this.assetDirectory, CatalogAssetLoader? loadAsset})
      : loadAsset = loadAsset ?? rootBundle.loadString;

  Future<QuestionCatalog> load() => _catalog ??= QuestionCatalog.load(
        assetDirectory: assetDirectory,
        loadAsset: loadAsset,
      );

  Future<Map<String, dynamic>> loadCourse(String courseId) async =>
      (await load()).buildCourse(courseId);
}

final edition3Catalog = CatalogRepository(assetDirectory: 'assets/questions3');
