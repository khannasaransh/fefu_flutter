import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen from turning off by itself. Where that is not possible, it
/// turns off as usual.
Future<void> keepScreenOn(bool on) async {
  try {
    await WakelockPlus.toggle(enable: on);
  } catch (_) {
    // Not worth stopping anything for.
  }
}
