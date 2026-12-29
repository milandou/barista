/// Adresse de l'API, fournie à la compilation :
///
/// `flutter run --dart-define=API_URL=http://192.168.1.80/api_barista`
///
/// L'administration travaille toujours sur les vraies données : il n'y a pas de
/// mode démonstration.
class AppConfig {
  static const String apiUrl = String.fromEnvironment('API_URL');
}
