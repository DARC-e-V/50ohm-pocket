import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/helpers/packagesListing.dart';
import 'package:fuenfzigohm/oss_licenses.dart';

void main() {
  testWidgets(
      'Flutter SDK packages without separate license files open with their shared SDK license',
      (tester) async {
    final flutterLicense =
        allDependencies.singleWhere((p) => p.name == 'flutter').license!;
    for (final name in [
      'flutter_localizations',
      'flutter_test',
      'flutter_web_plugins'
    ]) {
      final package = allDependencies.singleWhere((p) => p.name == name);
      expect(package.license, isNull);
      await tester.pumpWidget(
          MaterialApp(home: MiscOssLicenseSingle(package: package)));
      final displayed = tester
          .widget<Text>(find.byWidgetPredicate((w) =>
              w is Text &&
              (w.data?.contains('Redistribution and use') ?? false)))
          .data!;
      expect(displayed,
          flutterLicense.split('\n').map((line) => line.trim()).join('\n'));
      expect(tester.takeException(), isNull);
    }
  });
}
