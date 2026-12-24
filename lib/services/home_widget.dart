import '../data/app_state.dart';

/// The small lung on the phone's own home screen, outside the app (ADR-0040).
abstract interface class HomeWidget {
  /// Shows [app] from now on, also when the user has no widget yet: one can be
  /// added while the app is closed.
  Future<void> show(AppSnapshot app);
}

/// For platforms without one.
class NoHomeWidget implements HomeWidget {
  const NoHomeWidget();
  @override
  Future<void> show(AppSnapshot app) async {}
}
