import 'package:shared_preferences/shared_preferences.dart';

/// User preferences, kept between launches
class AppSettings {
  static const String _openFullscreenKey = 'open_fullscreen';
  static const String _transparentWindowKey = 'transparent_window';

  final SharedPreferences _preferences;

  AppSettings(this._preferences);

  /// Whether images open in fullscreen
  bool get openFullscreen => _preferences.getBool(_openFullscreenKey) ?? true;

  Future<void> setOpenFullscreen(bool value) =>
      _preferences.setBool(_openFullscreenKey, value);

  /// Whether the desktop shows behind the viewer in a normal window, rather
  /// than solid black
  bool get transparentWindow =>
      _preferences.getBool(_transparentWindowKey) ?? true;

  Future<void> setTransparentWindow(bool value) =>
      _preferences.setBool(_transparentWindowKey, value);
}
