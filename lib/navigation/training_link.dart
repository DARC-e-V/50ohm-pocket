import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';

/// Public link contract shared with the 50ohm website generator.
/// Section identifiers are stable; chapter/list positions are resolved locally.
class TrainingLink {
  final CatalogEdition edition;
  final String course;
  final String section;

  const TrainingLink._(this.edition, this.course, this.section);

  factory TrainingLink.parse(String value) {
    final uri = Uri.tryParse(value);
    const invalid = FormatException(
        'Dieser Übungslink ist ungültig. Bitte öffne ihn erneut auf 50ohm.de.');
    if (uri == null ||
        uri.scheme.toLowerCase() != 'fiftyohm' ||
        uri.host.toLowerCase() != 'train' ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasFragment) throw invalid;
    final parameters = uri.queryParametersAll;
    if (parameters.length != 3 ||
        !parameters.keys
            .toSet()
            .containsAll(['edition', 'course', 'section']) ||
        parameters.values.any((values) => values.length != 1)) throw invalid;
    final edition = parameters['edition']!.single;
    final course = parameters['course']!.single;
    final section = parameters['section']!.single;
    if ((edition != '3' && edition != '4') ||
        !catalogCourseIds.contains(course) ||
        section.length > 128 ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(section)) throw invalid;
    return TrainingLink._(
        CatalogEdition.fromStored(int.parse(edition)), course, section);
  }

  String get materialUrl => edition.websiteUrl('${course}_$section.html');

  Future<LinkedLesson> load() async {
    final catalog = await repositoryFor(edition).load();
    final data = catalog.buildCourse(course);
    final chapters = data['sections'] as List;
    for (var chapter = 0; chapter < chapters.length; chapter++) {
      final sections = chapters[chapter]['sections'] as List;
      for (var subchapter = 0; subchapter < sections.length; subchapter++) {
        if (sections[subchapter]['section'] == section) {
          return LinkedLesson(this, catalog, data, chapter, subchapter);
        }
      }
    }
    throw FormatException(
        'Dieser Abschnitt ist im verlinkten Kurs der ${edition.label} '
        'nicht verfügbar. Bitte prüfe den Link auf 50ohm.de.');
  }
}

class LinkedLesson {
  final TrainingLink link;
  final QuestionCatalog catalog;
  final Map<String, dynamic> data;
  final int chapter;
  final int subchapter;

  const LinkedLesson(
      this.link, this.catalog, this.data, this.chapter, this.subchapter);
}
