import 'package:material_ui/material_ui.dart';
import '../core/storage/storage_service.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;
  bool _loaded = false;

  ThemeMode get mode => _mode;
  bool get loaded => _loaded;

  Future<void> init() async {
    final saved = await StorageService.instance.themeMode;
    _mode = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _loaded = true;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    _mode = mode;
    final name = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await StorageService.instance.setThemeMode(name);
    notifyListeners();
  }

  Future<void> toggle() => setMode(
        _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
      );
}
