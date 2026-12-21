import 'dart:convert';

typedef CatalogAssetLoader = Future<String> Function(String path);

const catalogCourseIds = ['N', 'E', 'NE', 'A', 'EA', 'NEA'];

// Preserve the course names displayed by the app before courses were assembled
// from the question index and TOCs. TOC titles name the website editions.
const _courseTitles = {
  'N': 'Klasse N',
  'E': 'Von Klasse N zu E',
  'NE': 'Klasse E',
  'A': 'Von Klasse E zu A',
  'EA': 'Von Klasse N zu A',
  'NEA': 'Klasse A',
};

/// A single immutable question store with lightweight course structures.
///
/// Question order follows the index, while chapter/section order follows the
/// TOCs, matching the former asset generator. Every course is validated before
/// any of the data becomes available to callers.
class QuestionCatalog {
  final Map<String, Map<String, dynamic>> _questions;
  final Map<String, Map<String, dynamic>> _courseStructures;
  final Set<String> solutionQuestionIds;
  final Map<String, String> videoUrls;

  QuestionCatalog._(
    this._questions,
    this._courseStructures,
    Set<String> solutions,
    Map<String, String> videos,
  )   : solutionQuestionIds = Set.unmodifiable(solutions),
        videoUrls = Map.unmodifiable(videos);

  static Future<QuestionCatalog> load({
    required String assetDirectory,
    required CatalogAssetLoader loadAsset,
  }) async {
    final paths = [
      '$assetDirectory/Questions.json',
      '$assetDirectory/question_index.json',
      for (final course in catalogCourseIds) '$assetDirectory/toc/$course.json',
    ];
    final sources = await Future.wait(paths.map(loadAsset));
    final maps = [
      for (var i = 0; i < sources.length; i++)
        _map(jsonDecode(sources[i]), paths[i]),
    ];
    return QuestionCatalog.fromSources(
      catalog: maps[0],
      questionIndex: maps[1],
      tocs: {
        for (var i = 0; i < catalogCourseIds.length; i++)
          catalogCourseIds[i]: maps[i + 2],
      },
    );
  }

  factory QuestionCatalog.fromSources({
    required Map<String, dynamic> catalog,
    required Map<String, dynamic> questionIndex,
    required Map<String, Map<String, dynamic>> tocs,
  }) {
    final questions = <String, Map<String, dynamic>>{};
    void visitQuestions(Map<String, dynamic> node) {
      for (final raw in _list(node['questions'] ?? const [], 'questions')) {
        final question = _map(raw, 'question');
        final id = _string(question['number'], 'question number');
        if (questions.containsKey(id)) {
          throw FormatException('Duplicate catalog question: $id');
        }
        questions[id] = _freeze(question) as Map<String, dynamic>;
      }
      for (final raw in _list(node['sections'] ?? const [], 'sections')) {
        visitQuestions(_map(raw, 'catalog section'));
      }
    }

    visitQuestions(catalog);
    final entries = <String, Map<String, dynamic>>{};
    final editionsById = <String, List<String>>{};
    for (final entry in questionIndex.entries) {
      final value = _map(entry.value, 'index entry ${entry.key}');
      final editions = _list(value['editions'], '${entry.key} editions')
          .map((edition) => _string(edition, '${entry.key} edition'))
          .toList();
      if (editions.isEmpty ||
          editions.toSet().length != editions.length ||
          editions.any((e) => !catalogCourseIds.contains(e) && e != 'SWL')) {
        throw FormatException('Invalid editions for ${entry.key}');
      }
      _string(value['section'], '${entry.key} section');
      if (value['has_solution'] is! bool) {
        throw FormatException('Invalid solution flag for ${entry.key}');
      }
      entries[entry.key] = value;
      editionsById[entry.key] = editions;
    }

    final regularIds = editionsById.keys
        .where((id) => editionsById[id]!.contains('NEA'))
        .toSet();
    _expectEqualSets(
        'catalog and question index', questions.keys.toSet(), regularIds);
    final solutions =
        regularIds.where((id) => entries[id]!['has_solution'] == true).toSet();
    final videos = <String, String>{};
    final courses = <String, Map<String, dynamic>>{};

    for (final courseId in catalogCourseIds) {
      final toc = tocs[courseId];
      if (toc == null || toc['edition'] != courseId) {
        throw FormatException('Missing or mismatched TOC for $courseId');
      }
      final idsBySection = <String, List<String>>{};
      for (final id in entries.keys) {
        if (editionsById[id]!.contains(courseId)) {
          final sectionId = entries[id]!['section'] as String;
          (idsBySection[sectionId] ??= []).add(id);
        }
      }

      final emittedIds = <String>{};
      final seenSections = <String>{};
      final chapters = <Map<String, dynamic>>[];
      for (final rawChapter in _list(toc['chapters'], '$courseId chapters')) {
        final chapter = _map(rawChapter, '$courseId chapter');
        final chapterTitle = _string(chapter['title'], 'chapter title');
        final chapterVideo = _youtubeUrl(chapter['video_url']);
        final sections = <Map<String, dynamic>>[];
        for (final rawSection
            in _list(chapter['sections'], 'chapter sections')) {
          final section = _map(rawSection, '$courseId section');
          final sectionId = _string(section['ident'], 'section ident');
          if (!seenSections.add(sectionId)) {
            throw FormatException(
                'Duplicate TOC section $sectionId in $courseId');
          }
          final sectionTitle = _string(section['title'], 'section title');
          final video = _youtubeUrl(section['video_url']) ?? chapterVideo;
          final ids = idsBySection[sectionId] ?? const <String>[];
          if (ids.isEmpty) continue;
          for (final id in ids) {
            if (!questions.containsKey(id)) {
              throw FormatException('Question $id is missing in catalog');
            }
            if (!emittedIds.add(id)) {
              throw FormatException('Duplicate question $id in $courseId');
            }
            if (video != null) {
              final existing = videos[id];
              if (existing != null && existing != video) {
                throw FormatException('Conflicting video URLs for $id');
              }
              videos[id] = video;
            }
          }
          sections.add({
            'title': sectionTitle,
            'section': sectionId,
            'question_ids': ids,
          });
        }
        if (sections.isNotEmpty) {
          chapters.add({'title': chapterTitle, 'sections': sections});
        }
      }
      _expectEqualSets(
        '$courseId TOC and question index',
        emittedIds,
        idsBySection.values.expand((ids) => ids).toSet(),
      );
      courses[courseId] = _freeze({
        'title': _courseTitles[courseId],
        if (catalog['metadata'] != null) 'metadata': catalog['metadata'],
        'sections': chapters,
      }) as Map<String, dynamic>;
    }

    return QuestionCatalog._(questions, courses, solutions, videos);
  }

  /// New navigation lists, sharing only immutable question payloads.
  /// Filtering one view cannot change another course or the question store.
  Map<String, dynamic> buildCourse(String courseId) {
    final structure = _courseStructures[courseId];
    if (structure == null) {
      throw ArgumentError.value(courseId, 'courseId', 'Unsupported course');
    }
    return {
      'title': structure['title'],
      if (structure['metadata'] != null) 'metadata': structure['metadata'],
      'sections': [
        for (final chapter in structure['sections'] as List)
          {
            'title': chapter['title'],
            'sections': [
              for (final section in chapter['sections'] as List)
                {
                  'title': section['title'],
                  'section': section['section'],
                  'questions': [
                    for (final id in section['question_ids'] as List)
                      _questions[id]!,
                  ],
                },
            ],
          },
      ],
    };
  }
}

Map<String, dynamic> _map(dynamic value, String label) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('$label must be an object');
  }
  return value;
}

List<dynamic> _list(dynamic value, String label) {
  if (value is! List) throw FormatException('$label must be a list');
  return value;
}

String _string(dynamic value, String label) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$label must be a nonempty string');
  }
  return value;
}

dynamic _freeze(dynamic value) {
  if (value is Map<String, dynamic>) {
    return Map<String, dynamic>.unmodifiable(value.map(
      (key, child) => MapEntry(key, _freeze(child)),
    ));
  }
  if (value is List) return List<dynamic>.unmodifiable(value.map(_freeze));
  return value;
}

void _expectEqualSets(String label, Set<String> actual, Set<String> expected) {
  final missing = expected.difference(actual).toList()..sort();
  final extra = actual.difference(expected).toList()..sort();
  if (missing.isNotEmpty || extra.isNotEmpty) {
    throw FormatException('$label differ. Missing: $missing; extra: $extra');
  }
}

String? _youtubeUrl(dynamic value) {
  if (value == null || value.toString().trim().isEmpty) return null;
  final uri = Uri.tryParse(value.toString().trim());
  if (uri == null || uri.scheme != 'https') {
    throw FormatException('Invalid video URL: $value');
  }
  final host = uri.host.toLowerCase();
  String? videoId;
  if (host == 'youtu.be') {
    videoId = uri.pathSegments.firstOrNull;
  } else if ((host == 'youtube.com' || host == 'www.youtube.com') &&
      uri.path == '/watch') {
    videoId = uri.queryParameters['v'];
  }
  if (videoId == null || videoId.isEmpty) {
    throw FormatException('Unsupported video URL: $value');
  }
  final timestamp = uri.queryParameters['t'];
  return Uri.https('www.youtube.com', '/watch', {
    'v': videoId,
    if (timestamp != null && timestamp.isNotEmpty) 't': timestamp,
  }).toString();
}
