import 'package:wakelock_plus/wakelock_plus.dart';

import '../logging/app_log.dart';

/// Keeps the screen on while something needs it: reading, or a recording.
/// One ending never turns the screen off under the other. The phone itself
/// only honours this while the app is on screen.
abstract final class ScreenAwake {
  static bool _reading = false;
  static bool _recording = false;

  static Future<void> reading(bool on) {
    _reading = on;
    return _apply();
  }

  static Future<void> recording(bool on) {
    _recording = on;
    return _apply();
  }

  static Future<void> _apply() async {
    try {
      await WakelockPlus.toggle(enable: _reading || _recording);
    } catch (e) {
      AppLog.error('screen', 'could not change the screen timeout', e);
    }
  }
}
