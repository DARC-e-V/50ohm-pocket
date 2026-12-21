import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';

class SolutionIndex {
  static Set<String> _questionIds = const {};

  static Future<void> load({QuestionCatalog? catalog}) async {
    _questionIds = (catalog ?? await edition3Catalog.load()).solutionQuestionIds;
  }

  static bool hasSolution(String questionId) =>
      _questionIds.contains(questionId);

  static String urlFor(String questionId) =>
      Uri.https('50ohm.de', '/$questionId.html').toString();
}
