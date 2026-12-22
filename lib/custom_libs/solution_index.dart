import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';

class SolutionIndex {
  static Set<String> _questionIds = const {};

  static Future<void> load({QuestionCatalog? catalog}) async {
    _questionIds =
        (catalog ?? await edition3Catalog.load()).solutionQuestionIds;
  }

  static bool hasSolution(String questionId, {QuestionCatalog? catalog}) =>
      (catalog?.solutionQuestionIds ?? _questionIds).contains(questionId);

  static String urlFor(String questionId,
          {CatalogEdition edition = CatalogEdition.third}) =>
      edition.websiteUrl('$questionId.html');
}
