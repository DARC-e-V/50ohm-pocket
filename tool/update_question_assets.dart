import 'dart:convert';
import 'dart:io';

import '../lib/catalog/question_catalog.dart';

const _defaultQuestionIndexUrl =
    'https://50ohm.de/past/assets/question_index.json';
const _defaultTocBaseUrl = 'https://50ohm.de/past/assets/toc';

Future<void> main(List<String> arguments) async {
  final options = _options(arguments);
  if (options.containsKey('help')) {
    stderr.writeln(
      'Usage: dart run tool/update_question_assets.dart\n'
      'Optional: --question-index <URL or file> '
      '--toc-base-url <URL or directory> --assets-dir <directory>',
    );
    return;
  }
  final indexSource = options['question-index'] ?? _defaultQuestionIndexUrl;
  final tocBaseUrl = options['toc-base-url'] ?? _defaultTocBaseUrl;
  final directory = Directory(options['assets-dir'] ?? 'assets/questions3');
  final catalog = _readLocalMap(File('${directory.path}/Questions.json'));
  final legacySnapshot = File('assets/migrations/legacy_v1.json');
  if (!legacySnapshot.existsSync()) {
    throw StateError('${legacySnapshot.path} is missing. '
        'It is immutable and must never be regenerated.');
  }

  stdout.writeln('Loading question index from $indexSource');
  final indexText = await _readText(indexSource);
  final tocTexts = await Future.wait([
    for (final course in catalogCourseIds)
      _readText('$tocBaseUrl/$course.json'),
  ]);
  final loaded = QuestionCatalog.fromSources(
    catalog: catalog,
    questionIndex: (jsonDecode(indexText) as Map).cast<String, dynamic>(),
    tocs: {
      for (var i = 0; i < catalogCourseIds.length; i++)
        catalogCourseIds[i]:
            (jsonDecode(tocTexts[i]) as Map).cast<String, dynamic>(),
    },
  );

  // Validate all six courses before writing. Retain the original metadata and
  // index order; question payloads remain exclusively in Questions.json.
  Directory('${directory.path}/toc').createSync(recursive: true);
  File('${directory.path}/question_index.json').writeAsStringSync(indexText);
  for (var i = 0; i < catalogCourseIds.length; i++) {
    File('${directory.path}/toc/${catalogCourseIds[i]}.json')
        .writeAsStringSync(tocTexts[i]);
  }
  stdout.writeln('Updated question_index.json and six TOCs '
      '(${loaded.solutionQuestionIds.length} solutions, '
      '${loaded.videoUrls.length} video assignments).');
}

Map<String, String> _options(List<String> arguments) {
  final result = <String, String>{};
  for (var index = 0; index < arguments.length; index++) {
    final key = arguments[index].replaceFirst(RegExp(r'^--'), '');
    if (key == 'help') {
      result[key] = 'true';
    } else if (index + 1 < arguments.length) {
      result[key] = arguments[++index];
    } else {
      throw ArgumentError('Missing value for ${arguments[index]}');
    }
  }
  return result;
}

Map<String, dynamic> _readLocalMap(File file) =>
    (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>();

Future<String> _readText(String source) async {
  final uri = Uri.tryParse(source);
  if (uri == null || !uri.hasScheme) return File(source).readAsString();
  if (uri.scheme != 'https') {
    throw ArgumentError.value(source, 'source', 'Only HTTPS URLs are allowed');
  }

  Object? lastError;
  for (var attempt = 1; attempt <= 3; attempt++) {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.persistentConnection = false;
      request.headers
        ..set(HttpHeaders.userAgentHeader, '50ohm-pocket-question-updater')
        ..set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'HTTP ${response.statusCode} while loading $source',
          uri: uri,
        );
      }
      return await response.transform(utf8.decoder).join();
    } catch (error) {
      lastError = error;
      if (attempt < 3) {
        await Future<void>.delayed(Duration(milliseconds: 250 * attempt));
      }
    } finally {
      client.close(force: true);
    }
  }
  throw StateError('Could not load $source after 3 attempts: $lastError');
}
