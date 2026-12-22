import 'package:flutter/widgets.dart';

import 'catalog_edition.dart';
import 'question_catalog.dart';

class CatalogScope extends InheritedWidget {
  final CatalogEdition edition;
  final QuestionCatalog? catalog;

  const CatalogScope({
    super.key,
    required this.edition,
    required this.catalog,
    required super.child,
  });

  static CatalogScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatalogScope>();

  static CatalogEdition editionOf(BuildContext context) =>
      maybeOf(context)?.edition ?? CatalogEdition.third;

  @override
  bool updateShouldNotify(CatalogScope oldWidget) =>
      edition != oldWidget.edition || !identical(catalog, oldWidget.catalog);
}
