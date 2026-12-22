enum CatalogEdition {
  third(3, 'afu-2024-03', 'März 2024'),
  fourth(4, 'afu-2026-12', 'Dezember 2026');

  const CatalogEdition(this.number, this.eventVersion, this.published);

  final int number;
  final String eventVersion;
  final String published;

  static const settingsKey = 'catalogEdition';

  static CatalogEdition fromStored(dynamic value) =>
      value == 4 ? fourth : third;

  String get label => '$number. Auflage';
  String get questionsDirectory => 'assets/questions$number';
  String get questionsPath => '$questionsDirectory/Questions.json';
  String get imagesDirectory => 'assets/svgs$number';
  String get websitePath => this == third ? '/past' : '';
  String get validity => this == third
      ? 'Prüfung bis einschließlich 31. März 2027'
      : 'Prüfung ab 1. April 2027';

  String websiteUrl(String page) =>
      Uri.https('50ohm.de', '$websitePath/$page').toString();

  String questionId(String id) {
    if (id == 'EI303' || id == 'AI307') {
      return this == third ? 'EI303' : 'AI307';
    }
    return id;
  }
}

/// A shared learning identity; answer events retain their original question ID.
String learningQuestionId(String id) => id == 'AI307' ? 'EI303' : id;

Iterable<String> equivalentQuestionIds(String id) =>
    learningQuestionId(id) == 'EI303' ? const ['EI303', 'AI307'] : [id];
