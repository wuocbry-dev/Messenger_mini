import 'dart:async';

import 'package:flutter/widgets.dart';

/// Whether the app is on screen, from [WidgetsBindingObserver].
///
/// Notifications are only posted while [foreground] is false, and
/// [resumed] fires each time the app comes back so the session can catch up
/// on what it missed in the background.
class AppLifecycle extends ChangeNotifier with WidgetsBindingObserver {
  AppLifecycle({this._foreground = true});

  bool _foreground;
  bool _observing = false;
  final _resumed = StreamController<void>.broadcast();

  bool get foreground => _foreground;

  /// Fires when the app goes from background to foreground.
  Stream<void> get resumed => _resumed.stream;

  /// Starts following the real app lifecycle (not used in tests).
  void observe() {
    if (_observing) return;
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null) _foreground = state == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` is a short pause (permission dialog, notification shade):
    // the app is still visible, so it neither counts as leaving nor returning.
    if (state == AppLifecycleState.inactive) return;
    final now = state == AppLifecycleState.resumed;
    if (now == _foreground) return;
    _foreground = now;
    notifyListeners();
    if (now) _resumed.add(null);
  }

  @override
  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    _resumed.close();
    super.dispose();
  }
}
