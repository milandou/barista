import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/commande.dart';
import '../models/compte.dart';
import '../models/produit.dart';
import 'barista_api.dart';

class ApiHttp extends BaristaApi {
  final String _base;
  final http.Client _client;

  ApiHttp(String base, [http.Client? client])
      : _base = base.endsWith('/') ? base.substring(0, base.length - 1) : base,
        _client = client ?? http.Client();

  Future<dynamic> _appel(String methode, String chemin, [Object? corps]) async {
    final envoye = jeton;
    final http.Response r;
    try {
      final q = http.Request(methode, Uri.parse('$_base$chemin'))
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
      // Coupure, DNS, TLS, délai dépassé : même message pour le client.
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
          m['message'] as String? ?? 'Service momentanément indisponible.');
    }
    return j;
  }

  Map<String, dynamic> _objet(dynamic j) => j as Map<String, dynamic>;

  @override
  Future<Session> connexion(String telephone, String motDePasse) async =>
      Session.fromJson(_objet(await _appel('POST', '/auth/connexion',
          {'telephone': telephone, 'mot_de_passe': motDePasse})));

  @override
  Future<Session> inscription(
          String nom, String telephone, String motDePasse) async =>
      Session.fromJson(_objet(await _appel('POST', '/auth/inscription',
          {'nom': nom, 'telephone': telephone, 'mot_de_passe': motDePasse})));

  @override
  Future<void> deconnexion() =>
      _appel('POST', '/auth/deconnexion', const <String, dynamic>{});

  @override
  Future<Utilisateur> modifierProfil(Utilisateur u) async =>
      Utilisateur.fromJson(_objet(await _appel('PUT', '/profil', u.toJson())));

  @override
  Future<Catalogue> catalogue() async =>
      Catalogue.fromJson(_objet(await _appel('GET', '/catalogue')));

  @override
  Future<List<Adresse>> adresses() async => [
        for (final a in await _appel('GET', '/adresses') as List)
          Adresse.fromJson(_objet(a))
      ];

  @override
  Future<Adresse> enregistrerAdresse(Adresse a) async =>
      Adresse.fromJson(_objet(a.id.isEmpty
          ? await _appel('POST', '/adresses', a.toJson())
          : await _appel('PUT', '/adresses/${a.id}', a.toJson())));

  @override
  Future<void> supprimerAdresse(String id) => _appel('DELETE', '/adresses/$id');

  @override
  Future<List<Commande>> commandes() async => [
        for (final c in await _appel('GET', '/commandes') as List)
          Commande.fromJson(_objet(c))
      ];

  @override
  Future<Commande> commande(String reference) async =>
      Commande.fromJson(_objet(await _appel('GET', '/commandes/$reference')));

  @override
  Future<Commande> commander(BrouillonCommande b) async =>
      Commande.fromJson(_objet(await _appel('POST', '/commandes', b.toJson())));
}
