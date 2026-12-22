import 'package:flutter/material.dart';
import 'package:fuenfzigohm/catalog/catalog_scope.dart';
import 'package:fuenfzigohm/custom_libs/json.dart';
import 'package:fuenfzigohm/navigation/training_link.dart';
import 'package:fuenfzigohm/screens/question.dart';

class TrainingLinkPage extends StatefulWidget {
  final String url;

  const TrainingLinkPage({super.key, required this.url});

  @override
  State<TrainingLinkPage> createState() => _TrainingLinkPageState();
}

class _TrainingLinkPageState extends State<TrainingLinkPage> {
  late Future<LinkedLesson> _lesson;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _lesson = Future.sync(() => TrainingLink.parse(widget.url).load());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<LinkedLesson>(
        future: _lesson,
        builder: (context, snapshot) {
          final lesson = snapshot.data;
          if (lesson != null) {
            return CatalogScope(
              edition: lesson.link.edition,
              catalog: lesson.catalog,
              child: JsonWidget(
                Builder(
                  builder: (courseContext) => Question(
                    courseContext,
                    [lesson.subchapter],
                    lesson.chapter,
                    catalogEdition: lesson.link.edition,
                    learningMaterialUrl: lesson.link.materialUrl,
                  ),
                ),
                lesson.data,
                -1,
                edition: lesson.link.edition,
                catalog: lesson.catalog,
              ),
            );
          }
          return Scaffold(
            appBar: AppBar(title: const Text('In der App üben')),
            body: Center(
              child: snapshot.hasError
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            snapshot.error is FormatException
                                ? (snapshot.error as FormatException).message
                                : 'Die Fragen konnten nicht geladen werden. '
                                    'Bitte versuche es erneut.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          if (snapshot.error is! FormatException)
                            FilledButton(
                              onPressed: () => setState(_load),
                              child: const Text('Erneut versuchen'),
                            ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Zurück'),
                          ),
                        ],
                      ),
                    )
                  : const CircularProgressIndicator(
                      semanticsLabel: 'Übungsfragen werden geladen'),
            ),
          );
        },
      );
}
