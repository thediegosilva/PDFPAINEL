import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import '../services/settings.dart';

/// Disponibiliza as preferências e o cliente da API para toda a árvore.
class AppScope extends InheritedNotifier<AppSettings> {
  AppScope({super.key, required AppSettings settings, required super.child}) : super(notifier: settings);

  static AppSettings settingsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static final _clients = <String, ApiClient>{};

  /// Cliente da API para o servidor configurado (um por endereço, para reaproveitar o cache).
  static ApiClient apiOf(BuildContext context) {
    final url = settingsOf(context).serverUrl;
    return _clients.putIfAbsent(url, () => ApiClient(url));
  }
}
