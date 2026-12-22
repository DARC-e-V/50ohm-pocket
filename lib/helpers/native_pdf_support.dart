import 'dart:async';
import 'package:flutter/services.dart';

/// The platform resolves the bundled asset without requiring storage access.
class NativePdfSupport {
  static const channel = MethodChannel('de.darc.50ohm/pdf-support');

  static Future<bool> isSupported() async {
    try {
      return await channel
              .invokeMethod<bool>('isSupported')
              .timeout(const Duration(seconds: 3)) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  static Future<String> prepareAsset(String asset) async {
    final path = await channel
        .invokeMethod<String>('prepareAsset', asset)
        .timeout(const Duration(seconds: 15));
    if (path == null || path.isEmpty) throw StateError('PDF asset unavailable');
    return path;
  }

  static Future<void> openExternally(String path) =>
      channel.invokeMethod<void>('openExternally', path);
}
