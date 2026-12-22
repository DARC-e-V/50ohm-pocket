// Native PDF platform-view integration adapted from the DARC app.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show Theme;

/// Keeps the native PDF viewer's text accessible to VoiceOver and TalkBack.
class NativePdfReader extends StatefulWidget {
  const NativePdfReader({
    super.key,
    required this.path,
    required this.initialPage,
    required this.onLoaded,
    required this.onPageChanged,
    required this.onError,
  });

  static const viewType = 'de.darc.50ohm/ios-pdf';
  static const androidViewType = 'de.darc.50ohm/android-pdf';

  final String path;
  final int initialPage;
  final void Function(int pagesCount, int page) onLoaded;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onError;

  @override
  State<NativePdfReader> createState() => NativePdfReaderState();
}

class NativePdfReaderState extends State<NativePdfReader> {
  MethodChannel? _channel;
  bool _loaded = false;
  bool _darkMode = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_darkMode == dark) return;
    _darkMode = dark;
    if (_loaded) unawaited(_updateAppearance());
  }

  Future<void> _updateAppearance() async {
    try {
      await _channel?.invokeMethod<void>('setAppearance', _darkMode);
    } catch (_) {
      // Appearance must not prevent opening or navigating a document.
    }
  }

  String get _viewType => defaultTargetPlatform == TargetPlatform.android
      ? NativePdfReader.androidViewType
      : NativePdfReader.viewType;

  Future<void> _created(int id) async {
    if (!mounted) return;
    final channel = MethodChannel('$_viewType/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (mounted && _loaded && call.method == 'pageChanged') {
        final page = call.arguments;
        if (page is int) widget.onPageChanged(page);
      }
    });
    try {
      final info = await channel.invokeMapMethod<String, dynamic>('open', {
        'path': widget.path,
        'initialPage': widget.initialPage,
        'darkMode': _darkMode,
      }).timeout(const Duration(seconds: 35));
      if (!mounted) return;
      final count = info?['pagesCount'];
      final page = info?['page'];
      if (count is! int ||
          count < 1 ||
          page is! int ||
          page < 1 ||
          page > count) {
        throw StateError('Invalid native PDF document');
      }
      _loaded = true;
      unawaited(_updateAppearance());
      widget.onLoaded(count, page);
    } catch (_) {
      if (mounted) widget.onError();
    }
  }

  Future<void> jumpToPage(int page) async {
    final channel = _channel;
    if (!_loaded || channel == null) throw StateError('PDF is not ready');
    final actual = await channel.invokeMethod<int>('goToPage', page);
    if (actual == null) throw StateError('Page could not be opened');
    if (mounted) widget.onPageChanged(actual);
  }

  @override
  void dispose() {
    final channel = _channel;
    channel?.setMethodCallHandler(null);
    if (channel != null) {
      unawaited(
        channel.invokeMethod<void>('dispose').catchError((Object _) {}),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Hybrid composition keeps AndroidX's virtual accessibility nodes in the
      // native hierarchy so TalkBack can traverse the PDF text.
      return PlatformViewLink(
        viewType: _viewType,
        surfaceFactory: (context, controller) => AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: const {},
          hitTestBehavior: PlatformViewHitTestBehavior.opaque,
        ),
        onCreatePlatformView: (params) {
          final controller = PlatformViewsService.initExpensiveAndroidView(
            id: params.id,
            viewType: _viewType,
            layoutDirection: TextDirection.ltr,
            onFocus: () => params.onFocusChanged(true),
          );
          controller.addOnPlatformViewCreatedListener(
            params.onPlatformViewCreated,
          );
          controller.addOnPlatformViewCreatedListener(_created);
          unawaited(controller.create());
          return controller;
        },
      );
    }
    return UiKitView(viewType: _viewType, onPlatformViewCreated: _created);
  }
}
