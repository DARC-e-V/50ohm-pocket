import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';
import 'package:fuenfzigohm/navigation/training_link.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the public link contract preserves edition, course and section', () {
    final link = TrainingLink.parse(
        'fiftyohm://train?edition=4&course=NEA&section=erste_schritte');
    expect(link.edition, CatalogEdition.fourth);
    expect(link.course, 'NEA');
    expect(link.section, 'erste_schritte');
    expect(link.materialUrl, 'https://50ohm.de/NEA_erste_schritte.html');
    final past = TrainingLink.parse(
        'fiftyohm://train/?section=erste_schritte&course=N&edition=3');
    expect(past.materialUrl, 'https://50ohm.de/past/N_erste_schritte.html');
  });

  test('malformed, incomplete and ambiguous links are rejected', () {
    for (final link in [
      '',
      'fiftyohm://train',
      'https://train?edition=4&course=N&section=erste_schritte',
      'fiftyohm://delete?edition=4&course=N&section=erste_schritte',
      'fiftyohm://train/extra?edition=4&course=N&section=erste_schritte',
      'fiftyohm://user@train?edition=4&course=N&section=erste_schritte',
      'fiftyohm://train:123?edition=4&course=N&section=erste_schritte',
      'fiftyohm://train?edition=4&course=N&section=erste_schritte#extra',
      'fiftyohm://train?edition=5&course=N&section=erste_schritte',
      'fiftyohm://train?edition=04&course=N&section=erste_schritte',
      'fiftyohm://train?edition=4&course=SWL&section=erste_schritte',
      'fiftyohm://train?edition=4&course=XYZ&section=erste_schritte',
      'fiftyohm://train?edition=4&course=N',
      'fiftyohm://train?course=N&section=erste_schritte',
      'fiftyohm://train?edition=4&section=erste_schritte',
      'fiftyohm://train?edition=4&course=N&section=',
      'fiftyohm://train?edition=4&course=N&section=../erste_schritte',
      'fiftyohm://train?edition=4&course=N&section=%2Fetc%2Fpasswd',
      'fiftyohm://train?edition=4&course=N&section=erste_schritte&extra=1',
      'fiftyohm://train?edition=4&course=N&section=erste_schritte&course=NEA',
      'fiftyohm://train?edition=4&edition=3&course=N&section=erste_schritte',
      'fiftyohm://train?edition=4&course=N&section=erste_schritte&section=rufzeichen',
    ]) {
      expect(() => TrainingLink.parse(link), throwsFormatException,
          reason: link);
    }
  });

  for (final edition in CatalogEdition.values) {
    for (final course in catalogCourseIds) {
      test('${edition.number}/$course resolves identifiers to the exact lesson',
          () async {
        final data = await repositoryFor(edition).loadCourse(course);
        final chapters = data['sections'] as List;
        // Check both ends of the course; positions differ between editions
        // and between full courses and upgrades.
        for (final chapter in {0, chapters.length - 1}) {
          final sections = chapters[chapter]['sections'] as List;
          final subchapter = sections.length - 1;
          final ident = sections[subchapter]['section'];
          final link = TrainingLink.parse('fiftyohm://train?'
              'edition=${edition.number}&course=$course&section=$ident');
          final lesson = await link.load();
          expect(lesson.chapter, chapter);
          expect(lesson.subchapter, subchapter);
          expect(
              Json(lesson.data)
                  .getQuestionIds(lesson.chapter, lesson.subchapter),
              Json(data).getQuestionIds(chapter, subchapter));
          expect(lesson.data['title'], data['title']);
        }
      });
    }
    test(
        '${edition.number} rejects unknown sections and sections of other courses',
        () async {
      final missing = TrainingLink.parse('fiftyohm://train?'
          'edition=${edition.number}&course=N&section=gibt_es_nicht');
      await expectLater(missing.load(), throwsFormatException);
      final wrongCourse = TrainingLink.parse('fiftyohm://train?'
          'edition=${edition.number}&course=A&section=erste_schritte');
      await expectLater(wrongCourse.load(), throwsFormatException);
    });
  }
}
