import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/commande.dart';
import '../models/session.dart';

/// Erreur prête à afficher ; [code] sert aux traitements particuliers.
class ApiException implements Exception {
  final String code;
  final String message;

  /// Codes encore possibles avant blocage, après un code erroné.
  final int? essaisRestants;
  const ApiException(this.code, this.message, {this.essaisRestants});

  bool get horsLigne => code == 'reseau';

  @override
  String toString() => message;
}

/// Routes livreur du backend (voir backend/README.md de barista_app).
class LivreurApi {
  /// Remplaçable dans les tests.
  static LivreurApi instance = LivreurApi(AppConfig.apiUrl);

  final String _base;
  final http.Client _client;

  LivreurApi(String base, [http.Client? client])
      : _base = base.endsWith('/') ? base.substring(0, base.length - 1) : base,
        _client = client ?? http.Client();

  String? jeton;

  /// Appelé quand le serveur refuse le jeton.
  void Function()? surSessionExpiree;

  Future<dynamic> _appel(String methode, String chemin,
      {Object? corps, Map<String, String>? filtres}) async {
    if (_base.isEmpty) {
      throw const ApiException('configuration',
          'Aucun serveur configuré : compilez l\'application avec API_URL.');
    }
    final envoye = jeton;
    final http.Response r;
    try {
      final uri = Uri.parse('$_base$chemin').replace(
          queryParameters: filtres == null || filtres.isEmpty ? null : filtres);
      final q = http.Request(methode, uri)
        ..headers['Accept'] = 'application/json';
      if (envoye != null) q.headers['Authorization'] = 'Bearer $envoye';
      if (corps != null) {
        q.headers['Content-Type'] = 'application/json';
        q.body = jsonEncode(corps);
      }
      r = await _client
          .send(q)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ApiException('reseau',
          'Connexion impossible. Vérifiez votre réseau et réessayez.');
    }
    dynamic j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      throw const ApiException(
          'interne', 'Réponse inattendue du serveur. Réessayez plus tard.');
    }
    if (r.statusCode >= 400) {
      final m = j is Map<String, dynamic> ? j : const <String, dynamic>{};
      final code = m['erreur'] as String? ?? 'interne';
      if (code == 'session_expiree' && envoye == jeton) {
        surSessionExpiree?.call();
      }
      throw ApiException(code,
          m['message'] as String? ?? 'Service momentanément indisponible.',
          essaisRestants: m['essais_restants'] as int?);
    }
    return j;
  }

  static Map<String, dynamic> _objet(dynamic j) => j as Map<String, dynamic>;
  static List<T> _liste<T>(dynamic j, T Function(Map<String, dynamic>) f) =>
      [for (final x in j as List) f(_objet(x))];

  // Compte
  Future<Session> connexion(String telephone, String motDePasse) async =>
      Session.fromJson(_objet(await _appel('POST', '/livreur/connexion',
          corps: {'telephone': telephone, 'mot_de_passe': motDePasse})));
  Future<void> deconnexion() => _appel('POST', '/auth/deconnexion', corps: {});
  Future<void> changerMotDePasse(String actuel, String nouveau) =>
      _appel('PUT', '/livreur/mot_de_passe',
          corps: {'actuel': actuel, 'nouveau': nouveau});
  Future<Bilan> bilan() async =>
      Bilan.fromJson(_objet(await _appel('GET', '/livreur/bilan')));

  // Livraisons
  Future<List<Commande>> enCours() async =>
      _liste(await _appel('GET', '/livraisons'), Commande.fromJson);

  Future<PageResultats<Commande>> terminees(int page) async {
    final j = _objet(await _appel('GET', '/livraisons/terminees',
        filtres: {'page': '$page'}));
    return PageResultats(
        _liste(j['commandes'], Commande.fromJson), j['suite'] as bool);
  }

  Future<Commande> livraison(String reference) async =>
      Commande.fromJson(_objet(await _appel('GET', '/livraisons/$reference')));
  Future<Commande> partir(String reference) async => Commande.fromJson(
      _objet(await _appel('POST', '/livraisons/$reference/depart', corps: {})));
  Future<void> valider(String reference, String pin) =>
      _appel('POST', '/livraisons/$reference/valider', corps: {'pin': pin});
}
