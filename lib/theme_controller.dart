import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the app's [ThemeMode] and persists it across launches.
///
/// Use [themeController] (the app-wide singleton) in production. Tests can
/// pass their own instance to [YuikalApp] / [ProfileScreen].
class ThemeController extends ChangeNotifier {
  ThemeController({this.prefs});

  /// Injected for tests. When null, [SharedPreferences.getInstance] is used.
  final SharedPreferences? prefs;

  static const _key = 'theme_mode';

  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  /// Loads the saved preference. Call once during app startup.
  Future<void> load() async {
    final p = await _prefs();
    final value = p.getString(_key);
    _mode = _parse(value);
    notifyListeners();
  }

  /// Changes the active theme and persists the choice.
  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    final p = await _prefs();
    await p.setString(_key, mode.name);
  }

  Future<SharedPreferences> _prefs() async {
    final injected = prefs;
    if (injected != null) return injected;
    return SharedPreferences.getInstance();
  }

  static ThemeMode _parse(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }
}

/// App-wide singleton. Tests may replace it by passing their own.
final themeController = ThemeController();
