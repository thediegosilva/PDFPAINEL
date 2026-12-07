import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferências do app salvas localmente: tema e endereço do servidor.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs)
      : _themeMode = switch (_prefs.getString(_kTheme)) {
          'light' => ThemeMode.light,
          'system' => ThemeMode.system,
          _ => ThemeMode.dark, // escuro é o padrão, como no site
        },
        _serverUrl = _prefs.getString(_kServer) ?? defaultServerUrl;

  static const _kTheme = 'theme';
  static const _kServer = 'serverUrl';

  /// Pode ser definido no build: `--dart-define=PDFPAINEL_SERVER_URL=https://...`.
  static const defaultServerUrl = String.fromEnvironment('PDFPAINEL_SERVER_URL');

  static Future<AppSettings> load() async => AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  ThemeMode _themeMode;
  String _serverUrl;

  ThemeMode get themeMode => _themeMode;

  /// URL base do servidor do PDFPAINEL (sem barra no fim). Vazio = sem servidor.
  String get serverUrl => _serverUrl;
  bool get hasServer => _serverUrl.isNotEmpty;

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _prefs.setString(_kTheme, mode.name);
  }

  Future<void> setServerUrl(String url) async {
    _serverUrl = normalizeServerUrl(url);
    notifyListeners();
    await _prefs.setString(_kServer, _serverUrl);
  }
}

String normalizeServerUrl(String url) {
  var u = url.trim().replaceFirst(RegExp(r'/+$'), '');
  if (u.isNotEmpty && !u.contains('://')) u = 'https://$u';
  return u;
}
