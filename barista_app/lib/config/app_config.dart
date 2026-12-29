/// Réglages de compilation.
///
/// `flutter run --dart-define=API_URL=https://api.exemple.com`
///
/// Sans `API_URL`, l'application tourne en mode démonstration : données
/// locales, aucune commande réelle, et un bandeau le signale à l'écran.
class AppConfig {
  static const String apiUrl = String.fromEnvironment('API_URL');
  static const bool demo = apiUrl == '';
}
