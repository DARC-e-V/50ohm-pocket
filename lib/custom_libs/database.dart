import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/catalog/catalog_repository.dart';

import 'package:fuenfzigohm/learning_state/learning_state_repository.dart';
import 'package:fuenfzigohm/learning_state/legacy_progress_migrator.dart';
import 'package:fuenfzigohm/custom_libs/solution_index.dart';
import 'package:fuenfzigohm/custom_libs/video_index.dart';

class Database {
  var progress;
  var settings;
  var bookmarks;

  load() async {
    await Hive.initFlutter();
    settings = await Hive.openBox('settings');
    final edition =
        CatalogEdition.fromStored(settings.get(CatalogEdition.settingsKey));
    final catalog = await repositoryFor(edition).load();
    await Future.wait([
      SolutionIndex.load(catalog: catalog),
      VideoIndex.load(catalog: catalog),
    ]);
    progress = await Hive.openBox('progress');
    bookmarks = await Hive.openBox('bookmarks');
    final learningEvents = await Hive.openBox('learning_events_v1');
    final learningStateRepository = LearningStateRepository(
      eventsBox: learningEvents,
      settingsBox: settings,
    );
    await LegacyProgressMigrator(
      legacyProgressBox: progress,
      settingsBox: settings,
      learningStateRepository: learningStateRepository,
    ).migrateIfNeeded();
    return [progress, settings, learningStateRepository, bookmarks];
  }
}

class Databaseobj {
  BuildContext context;

  Databaseobj(this.context);

  write(mainchapter, chapter, subchapter, resultlist) {
    int i = 0;
    for (var result in resultlist) {
      if (result.isEmpty) {
        i++;
        continue;
      }

      result = result.map((x) => x ? 1 : 0).toList();

      // List list = DatabaseWidget.of(context).database.get("[$mainchapter][$chapter][${subchapter[0]}]");
      //print("liste :: $list");
      try {
        List list = DatabaseWidget.of(context).prog_database.get(
            subchapter.length == 0
                ? "[$mainchapter][$chapter]"
                : "[$mainchapter][$chapter][${subchapter[i]}]");
        int x = 0;
        List<dynamic> updatedres = list.map((item) {
          x++;
          return item + result[x - 1];
        }).toList();
        DatabaseWidget.of(context).prog_database.put(
            subchapter.length == 0
                ? "[$mainchapter][$chapter]"
                : "[$mainchapter][$chapter][${subchapter[i]}]",
            updatedres);
      } catch (e) {
        DatabaseWidget.of(context).prog_database.put(
            subchapter.length == 0
                ? "[$mainchapter][$chapter]"
                : "[$mainchapter][$chapter][${subchapter[i]}]",
            (result as List<dynamic>));
      }
      i++;
    }
  }

  read(mainchapter, chapter, subchapter) {
    try {
      List<dynamic> list = DatabaseWidget.of(context).prog_database.get(
          subchapter == null
              ? "[$mainchapter][$chapter]"
              : "[$mainchapter][$chapter][$subchapter]");
      return (list.fold(0, (var x, element) => element + x) /
          (list.length * 3));
    } catch (e) {
      return 0.0;
    }
  }

  /// Returns the score for a single question at a specific index within a subchapter/chapter.
  /// Returns 0 if not found.
  int getQuestionScore(
      int mainchapter, int chapter, int? subchapter, int questionIndex) {
    try {
      String key = subchapter == null || subchapter == -1
          ? "[$mainchapter][$chapter]"
          : "[$mainchapter][$chapter][$subchapter]";
      List<dynamic>? scores = DatabaseWidget.of(context).prog_database.get(key);
      if (scores != null && questionIndex < scores.length) {
        return (scores[questionIndex] as int?) ?? 0;
      }
    } catch (e) {
      // Return 0 on error
    }
    return 0;
  }

  /// Returns a list of scores for ALL questions based on the provided question keys.
  /// Each key is [mainchapter, chapter, subchapter, questionIndex].
  /// Unanswered questions get score 0.
  /// Optimized: caches DB lookups per subchapter to reduce from O(questions) to O(subchapters).
  List<int> getAllQuestionScoresFromKeys(List<List<int>> questionKeys) {
    List<int> allScores = [];

    // Cache to avoid redundant DB lookups for same subchapter
    String? lastDbKey;
    List<dynamic>? cachedScores;

    for (var key in questionKeys) {
      int mainchapter = key[0];
      int chapter = key[1];
      int? subchapter = key[2] == -1 ? null : key[2];
      int questionIndex = key[3];

      String currentDbKey = subchapter == null
          ? "[$mainchapter][$chapter]"
          : "[$mainchapter][$chapter][$subchapter]";

      if (currentDbKey != lastDbKey) {
        lastDbKey = currentDbKey;
        try {
          cachedScores =
              DatabaseWidget.of(context).prog_database.get(currentDbKey);
        } catch (e) {
          cachedScores = null;
        }
      }

      int score = 0;
      if (cachedScores != null && questionIndex < cachedScores.length) {
        score = (cachedScores[questionIndex] as int?) ?? 0;
      }
      allScores.add(score);
    }

    return allScores;
  }

  writeSingle(
      mainchapter, chapter, subchapter, int questionIndex, bool correct) {
    String key = subchapter == null
        ? "[$mainchapter][$chapter]"
        : "[$mainchapter][$chapter][$subchapter]";

    int value = correct ? 1 : 0;

    try {
      List<dynamic> list = DatabaseWidget.of(context).prog_database.get(key);
      if (questionIndex < list.length) {
        list[questionIndex] = list[questionIndex] + value;
        DatabaseWidget.of(context).prog_database.put(key, list);
      } else {
        // If list is too short, create/extend it
        List<dynamic> newList = list;
        while (newList.length <= questionIndex) {
          newList.add(0);
        }
        newList[questionIndex] = newList[questionIndex] + value;
        DatabaseWidget.of(context).prog_database.put(key, newList);
      }
    } catch (e) {
      List<dynamic> newList = List.generate(questionIndex + 1, (i) => 0);
      newList[questionIndex] = value;
      DatabaseWidget.of(context).prog_database.put(key, newList);
    }
  }
}

class DatabaseWidget extends InheritedWidget {
  final Box settings_database;
  final Box prog_database;
  final LearningStateRepository learningStateRepository;
  final Box bookmarks_database;

  const DatabaseWidget({
    required this.settings_database,
    required this.prog_database,
    required this.learningStateRepository,
    required this.bookmarks_database,
    required Widget child,
  }) : super(child: child);

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;

  static DatabaseWidget? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DatabaseWidget>();

  static DatabaseWidget of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DatabaseWidget>()!;
}
