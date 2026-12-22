import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late QuestionCatalog catalog;
  late Map<String, dynamic> golden;
  late Map<String, Map<String, dynamic>> originalQuestions;

  setUpAll(() async {
    catalog = await QuestionCatalog.load(
      assetDirectory: 'assets/questions3',
      loadAsset: rootBundle.loadString,
    );
    // Frozen from the six pre-refactor course assets, not generated from the
    // new index/TOC loader. Only question IDs replace duplicated payloads.
    golden = jsonDecode(
      File('test/fixtures/catalog3_courses.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final official = jsonDecode(
      await rootBundle.loadString('assets/questions3/Questions.json'),
    );
    originalQuestions = {};
    void visit(dynamic node) {
      if (node is Map<String, dynamic>) {
        if (node['number'] is String) originalQuestions[node['number']] = node;
        node.values.forEach(visit);
      } else if (node is List) {
        node.forEach(visit);
      }
    }

    visit(official);
  });

  for (final courseId in catalogCourseIds) {
    test('$courseId retains the old course content and positions', () {
      final expected = _expandGolden(golden[courseId], originalQuestions)
          as Map<String, dynamic>;
      final actual = catalog.buildCourse(courseId);
      expect(_withLegacyTitle(actual, expected), expected);
      expect(
        _references(Json(actual)),
        _references(Json(expected)),
        reason: 'Lesson navigation and practice positions must be unchanged',
      );
    });
  }

  test('all former solution and video assignments are unchanged', () {
    final solutions = jsonDecode(
      File('test/fixtures/catalog3_solutions.json').readAsStringSync(),
    ) as Map;
    final videos = jsonDecode(
      File('test/fixtures/catalog3_videos.json').readAsStringSync(),
    ) as Map;
    expect(catalog.solutionQuestionIds,
        (solutions['question_ids'] as List).toSet());
    expect(catalog.videoUrls, videos['question_urls']);
  });

  test('filtering one view cannot alter any other course or later load', () {
    final first = catalog.buildCourse('NEA');
    final baseline = jsonEncode(catalog.buildCourse('NEA'));
    filterQuestionSections(first, {3});
    (first['sections'] as List).clear();
    expect(jsonEncode(catalog.buildCourse('NEA')), baseline);
    final expected =
        _expandGolden(golden['N'], originalQuestions) as Map<String, dynamic>;
    expect(_withLegacyTitle(catalog.buildCourse('N'), expected), expected);

    final question = (catalog.buildCourse('N')['sections'] as List)
        .first['sections']
        .first['questions']
        .first as Map;
    expect(() => question['question'] = 'Changed', throwsUnsupportedError);
    expect(_withLegacyTitle(catalog.buildCourse('N'), expected), expected);
  });

  test('parallel course loads share one source read but get independent views',
      () async {
    final reads = <String>[];
    final repository = CatalogRepository(
      assetDirectory: 'assets/questions3',
      loadAsset: (path) {
        reads.add(path);
        return rootBundle.loadString(path);
      },
    );
    final results = await Future.wait([
      repository.loadCourse('N'),
      repository.loadCourse('E'),
      repository.loadCourse('N'),
    ]);
    expect(reads, hasLength(8));
    expect(reads.toSet(), hasLength(8));
    expect(results[0], results[2]);
    expect(identical(results[0], results[2]), isFalse);
    (results[0]['sections'] as List).clear();
    expect(results[2]['sections'], isNotEmpty);
  });

  test('unsupported course is rejected', () {
    expect(() => catalog.buildCourse('SWL'), throwsArgumentError);
  });

  test('SWL questions stay outside the regular catalog and solution set', () {
    final sources = _smallSources();
    sources.index['SWL001'] = {
      'editions': ['SWL'],
      'section': 'swl',
      'has_solution': true,
    };
    final result = sources.build();
    expect(Json(result.buildCourse('NEA')).getAllQuestionIds(-1), ['NA101']);
    expect(result.solutionQuestionIds, {'NA101'});
  });

  test('missing and extra regular index entries are rejected', () {
    final missing = _smallSources()..index.clear();
    expect(missing.build, throwsFormatException);
    final extra = _smallSources();
    extra.index['NA102'] = {
      'editions': ['NEA'],
      'section': 'test',
      'has_solution': false,
    };
    expect(extra.build, throwsFormatException);
  });

  test('duplicate catalog IDs are rejected', () {
    final sources = _smallSources();
    (sources.questions['questions'] as List).add({'number': 'NA101'});
    expect(sources.build, throwsFormatException);
  });

  test('missing, duplicate and mismatched TOC sections are rejected', () {
    final missing = _smallSources();
    (missing.tocs['NEA']!['chapters'] as List).clear();
    expect(missing.build, throwsFormatException);
    final duplicate = _smallSources();
    final sections = duplicate.tocs['NEA']!['chapters'][0]['sections'] as List;
    sections.add(Map<String, String>.from(sections.first as Map));
    expect(duplicate.build, throwsFormatException);
    final mismatched = _smallSources();
    mismatched.tocs['NEA']!['edition'] = 'A';
    expect(mismatched.build, throwsFormatException);
  });

  test('chapter fallback preserves YouTube video and timestamp normalization',
      () {
    final sources = _smallSources();
    sources.tocs['NEA']!['chapters'][0]['video_url'] =
        'https://youtu.be/example?t=42s&list=ignored';
    final result = sources.build();
    expect(result.videoUrls, {
      'NA101': 'https://www.youtube.com/watch?v=example&t=42s',
    });
  });

  test('invalid and contradictory video assignments are rejected', () {
    final invalid = _smallSources();
    invalid.tocs['NEA']!['chapters'][0]['video_url'] =
        'https://example.com/video';
    expect(invalid.build, throwsFormatException);
    final conflict = _smallSources();
    conflict.index['NA101']['editions'] = ['N', 'NEA'];
    conflict.tocs['N']!['chapters'] =
        jsonDecode(jsonEncode(conflict.tocs['NEA']!['chapters']));
    conflict.tocs['N']!['chapters'][0]['video_url'] = 'https://youtu.be/first';
    conflict.tocs['NEA']!['chapters'][0]['video_url'] =
        'https://youtu.be/second';
    expect(conflict.build, throwsFormatException);
  });
}

// The display title now matches onboarding. Keep the historical fixture intact
// and compare every other field against the original course assets.
Map<String, dynamic> _withLegacyTitle(
        Map<String, dynamic> actual, Map<String, dynamic> expected) =>
    {...actual, 'title': expected['title']};

dynamic _expandGolden(
    dynamic node, Map<String, Map<String, dynamic>> questions) {
  if (node is Map<String, dynamic>) {
    return node.map((key, value) => MapEntry(
        key,
        key == 'questions'
            ? [for (final id in value as List) questions[id]!]
            : _expandGolden(value, questions)));
  }
  if (node is List)
    return node.map((v) => _expandGolden(v, questions)).toList();
  return node;
}

List<List<Object?>> _references(Json data) => [
      for (final ref in data.getQuestionReferences(-1))
        [
          ref.mainChapter,
          ref.chapter,
          ref.subchapter,
          ref.questionIndex,
          ref.questionId
        ],
    ];

({
  Map<String, dynamic> questions,
  Map<String, dynamic> index,
  Map<String, Map<String, dynamic>> tocs,
  QuestionCatalog Function() build
}) _smallSources() {
  final questions = <String, dynamic>{
    'questions': [
      {'number': 'NA101'}
    ]
  };
  final index = <String, dynamic>{
    'NA101': {
      'editions': ['NEA'],
      'section': 'test',
      'has_solution': true
    },
  };
  final tocs = <String, Map<String, dynamic>>{
    for (final courseId in catalogCourseIds)
      courseId: {
        'edition': courseId,
        'chapters': [
          if (courseId == 'NEA')
            {
              'title': 'Chapter',
              'sections': [
                {'ident': 'test', 'title': 'Section'}
              ],
            }
        ],
      },
  };
  return (
    questions: questions,
    index: index,
    tocs: tocs,
    build: () => QuestionCatalog.fromSources(
        catalog: questions, questionIndex: index, tocs: tocs)
  );
}
