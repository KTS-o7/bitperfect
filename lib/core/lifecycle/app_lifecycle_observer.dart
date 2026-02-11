import 'package:flutter/widgets.dart';

/// Observes app lifecycle changes and invokes callbacks for:
/// - [onPaused]: App moved to background (save state)
/// - [onResumed]: App returned to foreground
/// - [onDetached]: App is being terminated (cleanup resources)
class AppLifecycleObserver extends WidgetsBindingObserver {
  AppLifecycleObserver({this.onPaused, this.onResumed, this.onDetached});

  final VoidCallback? onPaused;
  final VoidCallback? onResumed;
  final VoidCallback? onDetached;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        onPaused?.call();
        break;
      case AppLifecycleState.resumed:
        onResumed?.call();
        break;
      case AppLifecycleState.detached:
        onDetached?.call();
        break;
      case AppLifecycleState.hidden:
        // Treat hidden same as paused for our purposes
        onPaused?.call();
        break;
    }
  }

  /// Registers this observer with the widgets binding.
  void register() {
    WidgetsBinding.instance.addObserver(this);
  }

  /// Unregisters this observer from the widgets binding.
  void unregister() {
    WidgetsBinding.instance.removeObserver(this);
  }
}
