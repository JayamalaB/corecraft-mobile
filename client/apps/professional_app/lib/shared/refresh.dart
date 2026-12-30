import 'package:flutter/material.dart';

// How screens refresh (decided 30 Dec, UX):
// - pull down to refresh on every screen that shows server data (not on forms);
// - a quiet reload when the partner comes back to the app (see RefreshOnResume);
// - the screen always keeps what it shows; if fresh data could not be loaded, a short
//   message says so (refreshOrTell).

/// Shown when a refresh did not bring fresh data (no internet, server error).
const kRefreshFailed = "Couldn't refresh. Check your internet and try again.";

/// Runs [load] (a store's forced reload). When [gotFresh] is false afterwards, the screen
/// keeps its data and a short message says the refresh did not work.
Future<void> refreshOrTell(
  BuildContext context,
  Future<void> Function() load, {
  required bool Function() gotFresh,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  await load();
  if (gotFresh()) return;
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(kRefreshFailed)));
}

/// Calls [onResume] when the app comes back to the front after at least [after] away
/// (e.g. the partner answered a call or checked WhatsApp), so jobs, documents and the
/// account status are up to date without pulling. No spinner: screens keep their data.
class RefreshOnResume extends StatefulWidget {
  const RefreshOnResume({
    super.key,
    required this.onResume,
    required this.child,
    this.after = const Duration(seconds: 30),
  });

  final VoidCallback onResume;
  final Widget child;

  /// Shorter trips away (a quick glance at a notification) don't reload.
  final Duration after;

  @override
  State<RefreshOnResume> createState() => _RefreshOnResumeState();
}

class _RefreshOnResumeState extends State<RefreshOnResume> with WidgetsBindingObserver {
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _leftAt ??= DateTime.now();
      case AppLifecycleState.resumed:
        final leftAt = _leftAt;
        _leftAt = null;
        if (leftAt != null && DateTime.now().difference(leftAt) >= widget.after) widget.onResume();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
