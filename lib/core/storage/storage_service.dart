import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence: theme mode + per-user cart map.
/// Auth session is handled by Firebase Auth (persists itself).
class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  static const _kTheme = 'hi_theme_mode'; // 'light' | 'dark' | 'system'
  static const _kCartMap = 'hi_cart_map';
  static const _kAddress = 'hi_address';
  static const _kOnboarded = 'hi_onboarded';
  static const _kRecentSearches = 'hi_recent_searches';
  static const _kLocation = 'hi_location';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> init() async => _prefs = await SharedPreferences.getInstance();

  // --- Theme ---
  Future<String> get themeMode async =>
      (await prefs).getString(_kTheme) ?? 'system';

  Future<void> setThemeMode(String mode) async =>
      (await prefs).setString(_kTheme, mode);

  // --- Address ---
  Future<String?> get address async => (await prefs).getString(_kAddress);

  Future<void> setAddress(String address) async =>
      (await prefs).setString(_kAddress, address);

  // --- Cart map (per-user) ---
  Future<String?> get cartMapRaw async => (await prefs).getString(_kCartMap);

  Future<void> setCartMapRaw(String json) async =>
      (await prefs).setString(_kCartMap, json);

  // --- Onboarding ---
  Future<bool> get onboarded async =>
      (await prefs).getBool(_kOnboarded) ?? false;

  Future<void> setOnboarded() async =>
      (await prefs).setBool(_kOnboarded, true);

  // --- Recent searches ---
  Future<List<String>> get recentSearches async =>
      (await prefs).getStringList(_kRecentSearches) ?? const [];

  Future<void> addRecentSearch(String query) async {
    final p = await prefs;
    final list = p.getStringList(_kRecentSearches) ?? [];
    list.remove(query);
    list.insert(0, query);
    if (list.length > 8) list.removeRange(8, list.length);
    await p.setStringList(_kRecentSearches, list);
  }

  Future<void> clearRecentSearches() async =>
      (await prefs).remove(_kRecentSearches);

  // --- Delivery location label ---
  Future<String> get location async =>
      (await prefs).getString(_kLocation) ?? 'Deliver to Home';

  Future<void> setLocation(String loc) async =>
      (await prefs).setString(_kLocation, loc);
}
