import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';

class VideoIndex {
  static Map<String, String> _questionUrls = const {};

  static Future<void> load({QuestionCatalog? catalog}) async {
    _questionUrls = (catalog ?? await edition3Catalog.load()).videoUrls;
  }

  static bool hasVideo(String questionId, {QuestionCatalog? catalog}) =>
      (catalog?.videoUrls ?? _questionUrls).containsKey(questionId);

  static String? urlFor(String questionId, {QuestionCatalog? catalog}) =>
      (catalog?.videoUrls ?? _questionUrls)[questionId];
}
