import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Native Gradle dependencies are outside dart_pubspec_licenses' package graph.
void registerNativePdfLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'AndroidX PDF 1.0.0-beta01 (pdf-viewer, pdf-core, pdf-document-service)',
    ], await rootBundle.loadString('assets/AndroidX_PDF_LICENSE.txt'));
  });
}
