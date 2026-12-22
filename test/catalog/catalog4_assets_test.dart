import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';
import 'package:fuenfzigohm/catalog/question_catalog.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late QuestionCatalog catalog;
  late Map<String, Map<String, dynamic>> questions;

  setUpAll(() async {
    final raw = jsonDecode(
      await rootBundle.loadString('assets/questions4/Questions.json'),
    );
    questions = _questions(raw);
    catalog = await QuestionCatalog.load(
      assetDirectory: 'assets/questions4',
      loadAsset: rootBundle.loadString,
    );
  });

  test('edition 4 contains the complete question set for all six courses', () {
    expect(questions, hasLength(1744));
    final counts = {
      'N': 570,
      'E': 459,
      'NE': 1029,
      'A': 715,
      'EA': 1174,
      'NEA': 1744
    };
    for (final entry in counts.entries) {
      final ids = Json(catalog.buildCourse(entry.key)).getAllQuestionIds(-1);
      expect(ids, hasLength(entry.value), reason: entry.key);
      expect(ids.toSet(), hasLength(entry.value), reason: entry.key);
    }
    expect(catalog.solutionQuestionIds, hasLength(284));
    expect(catalog.videoUrls, hasLength(570));
  });

  test(
      'course projections retain every original question field and null answer',
      () {
    for (final id in catalogCourseIds) {
      for (final question in _questions(catalog.buildCourse(id)).values) {
        expect(question, questions[question['number']],
            reason: '$id/${question['number']}');
      }
    }
    final nullTextIds = questions.values
        .where((q) => q['answer_a'] == null)
        .map((q) => q['number'])
        .toSet();
    expect(nullTextIds, {
      'NB401',
      'AB601',
      'NB703',
      'AC510',
      'AF614',
      'AF613',
      'AF612',
      'NI104',
      'NI103'
    });
  });

  test(
      'every referenced SVG is bundled and has its authoritative inline alt text',
      () async {
    final referenced = <String>{};
    var uses = 0;
    for (final question in questions.values) {
      final pairs = {
        'picture_question': 'alt',
        for (final a in ['a', 'b', 'c', 'd']) 'picture_$a': 'alt_$a'
      };
      for (final pair in pairs.entries) {
        final picture = question[pair.key];
        if (picture == null) continue;
        uses++;
        expect(question[pair.value], isA<String>(),
            reason: '${question['number']}/${pair.value}');
        expect((question[pair.value] as String).trim(), isNotEmpty);
        referenced.add('assets/svgs4/$picture.svg');
      }
    }
    expect(uses, 685);
    expect(referenced, hasLength(685));
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(manifest.listAssets(),
        isNot(contains('assets/questions4/Alternativtexte.json')));
    final bundled = manifest
        .listAssets()
        .where((p) => p.startsWith('assets/svgs4/'))
        .toSet();
    expect(bundled, referenced);
    await Future.wait(referenced.map((path) async {
      expect((await rootBundle.load(path)).lengthInBytes, greaterThan(0),
          reason: path);
    }));
  });

  test('added and removed IDs match the reviewed edition change', () async {
    final old = _questions(jsonDecode(
      await rootBundle.loadString('assets/questions3/Questions.json'),
    ));
    expect(questions.keys.toSet().difference(old.keys.toSet()), {
      'AG321',
      'AG322',
      'AG323',
      'AG324',
      'AI307',
      'EG317',
      'EG318',
      'EG319',
      'EG320',
      'EI305',
      'EI306',
    });
    expect(old.keys.toSet().difference(questions.keys.toSet()), {
      'AC518',
      'AG220',
      'AG221',
      'AG308',
      'AG309',
      'AG310',
      'EC101',
      'EC102',
      'EC103',
      'EG312',
      'EG313',
      'EG314',
      'EG315',
      'EG316',
      'EI303',
      'EK210',
      'VE519',
    });
    expect(
        questions.keys.toSet().intersection(old.keys.toSet()), hasLength(1733));
    expect(_questions(catalog.buildCourse('A')), contains('AI307'));
    expect(_questions(catalog.buildCourse('E')), isNot(contains('AI307')));
  });

  test(
      'edition 3 remains active and edition 4 attribution and validity are bundled',
      () async {
    expect(edition3Catalog.assetDirectory, 'assets/questions3');
    expect(Json(await edition3Catalog.loadCourse('NEA')).getAllQuestionIds(-1),
        hasLength(1750));
    final source =
        jsonDecode(await rootBundle.loadString('assets/questions4/source.json'))
            as Map;
    expect(source['valid_from'], '2027-04-01');
    expect(source['edition_label'], '4. Auflage, Dezember 2026');
    expect(source['question_count'], 1744);
    expect(source['svg_count'], 685);
    final notice = await rootBundle.loadString('assets/questions4/README.txt');
    expect(notice, contains('Datenlizenz'));
    expect(notice, contains('4. Auflage, Dezember 2026'));
  });
}

Map<String, Map<String, dynamic>> _questions(dynamic node) {
  final result = <String, Map<String, dynamic>>{};
  void visit(dynamic value) {
    if (value is Map<String, dynamic>) {
      final number = value['number'];
      if (number is String) {
        expect(result.containsKey(number), isFalse,
            reason: 'Duplicate question $number');
        result[number] = value;
      }
      value.values.forEach(visit);
    } else if (value is List) {
      value.forEach(visit);
    }
  }

  visit(node);
  return result;
}
