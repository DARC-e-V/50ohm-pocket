import 'package:flutter/widgets.dart';

/// Capture iOS link events even while the database is still loading and no
/// Navigator exists. Android's initial URI is handled by the initial routes.
class TrainingLinkInbox extends ChangeNotifier with WidgetsBindingObserver {
  String? _pending;

  TrainingLinkInbox() {
    WidgetsBinding.instance.addObserver(this);
  }

  String? takePending() {
    final link = _pending;
    _pending = null;
    return link;
  }

  @override
  Future<bool> didPushRouteInformation(
      RouteInformation routeInformation) async {
    if (routeInformation.uri.scheme.toLowerCase() != 'fiftyohm') return false;
    _pending = routeInformation.uri.toString();
    notifyListeners();
    return true;
  }

  @override
  Future<bool> didPushRoute(String route) => didPushRouteInformation(
      RouteInformation(uri: Uri.tryParse(route) ?? Uri()));

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
