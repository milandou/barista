import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/banniere.dart';
import '../models/commande.dart';
import '../models/compte.dart';
import '../models/produit.dart';
import '../models/tableau.dart';

/// Erreur prête à afficher ; [code] sert aux traitements particuliers.
class ApiException implements Exception {
  final String code;
  final String message;
  const ApiException(this.code, this.message);

  bool get horsLigne => code == 'reseau';

  @override
  String toString() => message;
}

/// Routes `/admin` du backend (voir backend/README.md de barista_app).
class AdminApi {
  /// Remplaçable dans les tests.
  static AdminApi instance = AdminApi(AppConfig.apiUrl);

  final String _base;
  final http.Client _client;

  AdminApi(String base, [http.Client? client])
      : _base = base.endsWith('/') ? base.substring(0, base.length - 1) : base,
        _client = client ?? http.Client();

  String? jeton;

  /// Appelé quand le serveur refuse le jeton.
  void Function()? surSessionExpiree;

  Future<dynamic> _appel(String methode, String chemin,
      {Object? corps, Uint8List? octets, Map<String, String>? filtres}) async {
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
      if (octets != null) {
        q.headers['Content-Type'] = 'application/octet-stream';
        q.bodyBytes = octets;
      } else if (corps != null) {
        q.headers['Content-Type'] = 'application/json';
        q.body = jsonEncode(corps);
      }
      r = await _client
          .send(q)
          .then(http.Response.fromStream)
          .timeout(Duration(seconds: octets == null ? 15 : 60));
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
          m['message'] as String? ?? 'Service momentanément indisponible.');
    }
    return j;
  }

  static Map<String, dynamic> _objet(dynamic j) => j as Map<String, dynamic>;
  static List<T> _liste<T>(dynamic j, T Function(Map<String, dynamic>) f) =>
      [for (final x in j as List) f(_objet(x))];

  // Compte
  Future<Session> connexion(String telephone, String motDePasse) async =>
      Session.fromJson(_objet(await _appel('POST', '/admin/connexion',
          corps: {'telephone': telephone, 'mot_de_passe': motDePasse})));
  Future<void> deconnexion() => _appel('POST', '/auth/deconnexion', corps: {});
  Future<void> changerMotDePasse(String actuel, String nouveau) =>
      _appel('PUT', '/admin/mot_de_passe',
          corps: {'actuel': actuel, 'nouveau': nouveau});

  // Commandes
  Future<Tableau> tableau() async =>
      Tableau.fromJson(_objet(await _appel('GET', '/admin/tableau')));

  Future<PageResultats<Commande>> commandes(
      {String statut = '',
      String recherche = '',
      String client = '',
      String livreur = '',
      int page = 1}) async {
    final j = _objet(await _appel('GET', '/admin/commandes', filtres: {
      if (statut.isNotEmpty) 'statut': statut,
      if (recherche.isNotEmpty) 'q': recherche,
      if (client.isNotEmpty) 'client': client,
      if (livreur.isNotEmpty) 'livreur': livreur,
      if (page > 1) 'page': '$page',
    }));
    return PageResultats(
        _liste(j['commandes'], Commande.fromJson), j['suite'] as bool);
  }

  Future<Commande> commande(String reference) async => Commande.fromJson(
      _objet(await _appel('GET', '/admin/commandes/$reference')));

  Future<Commande> changerStatut(String reference, StatutCommande s,
          {String? livreurId}) async =>
      Commande.fromJson(_objet(await _appel(
          'POST', '/admin/commandes/$reference/statut', corps: {
        'statut': s.code,
        if (livreurId != null) 'livreur_id': livreurId
      })));

  Future<Commande> attribuer(String reference, String livreurId) async =>
      Commande.fromJson(_objet(await _appel(
          'POST', '/admin/commandes/$reference/livreur',
          corps: {'livreur_id': livreurId})));

  // Catalogue
  Future<(List<Categorie>, List<Produit>)> catalogue() async {
    final j = _objet(await _appel('GET', '/admin/catalogue'));
    return (
      _liste(j['categories'], Categorie.fromJson),
      _liste(j['produits'], Produit.fromJson)
    );
  }

  Future<Produit> enregistrerProduit(Produit p) async =>
      Produit.fromJson(_objet(p.id.isEmpty
          ? await _appel('POST', '/admin/produits', corps: p.toJson())
          : await _appel('PUT', '/admin/produits/${p.id}', corps: p.toJson())));

  Future<Produit> disponibilite(String id, bool disponible) async =>
      Produit.fromJson(_objet(await _appel(
          'POST', '/admin/produits/$id/disponible',
          corps: {'disponible': disponible})));

  Future<void> supprimerProduit(String id) =>
      _appel('DELETE', '/admin/produits/$id');

  Future<Produit> envoyerPhoto(String id, Uint8List octets) async =>
      Produit.fromJson(_objet(
          await _appel('POST', '/admin/produits/$id/photo', octets: octets)));

  Future<Produit> supprimerPhoto(String id) async => Produit.fromJson(
      _objet(await _appel('DELETE', '/admin/produits/$id/photo')));

  Future<List<Categorie>> enregistrerCategorie(
      String? id, String nom, String icone) async {
    final corps = {'nom': nom, 'icone': icone};
    return _liste(
        id == null
            ? await _appel('POST', '/admin/categories', corps: corps)
            : await _appel('PUT', '/admin/categories/$id', corps: corps),
        Categorie.fromJson);
  }

  Future<List<Categorie>> supprimerCategorie(String id) async => _liste(
      await _appel('DELETE', '/admin/categories/$id'), Categorie.fromJson);

  // Carrousel de l'accueil client
  Future<List<Banniere>> bannieres() async =>
      _liste(await _appel('GET', '/admin/bannieres'), Banniere.fromJson);
  Future<Banniere> enregistrerBanniere(Banniere b) async =>
      Banniere.fromJson(_objet(b.id.isEmpty
          ? await _appel('POST', '/admin/bannieres', corps: b.toJson())
          : await _appel('PUT', '/admin/bannieres/${b.id}',
              corps: b.toJson())));
  Future<void> envoyerImageBanniere(String id, Uint8List octets) =>
      _appel('POST', '/admin/bannieres/$id/photo', octets: octets);
  Future<List<Banniere>> ordonnerBannieres(List<String> ids) async => _liste(
      await _appel('POST', '/admin/bannieres/ordre', corps: {'ids': ids}),
      Banniere.fromJson);
  Future<void> supprimerBanniere(String id) =>
      _appel('DELETE', '/admin/bannieres/$id');

  // Réglages
  Future<Reglages> reglages() async =>
      Reglages.fromJson(_objet(await _appel('GET', '/admin/reglages')));
  Future<Reglages> modifierReglages(Reglages r) async => Reglages.fromJson(
      _objet(await _appel('PUT', '/admin/reglages', corps: r.toJson())));

  // Clients et livreurs
  Future<PageResultats<Client>> clients(
      {String recherche = '', int page = 1}) async {
    final j = _objet(await _appel('GET', '/admin/clients', filtres: {
      if (recherche.isNotEmpty) 'q': recherche,
      if (page > 1) 'page': '$page',
    }));
    return PageResultats(
        _liste(j['clients'], Client.fromJson), j['suite'] as bool);
  }

  Future<List<Livreur>> livreurs() async =>
      _liste(await _appel('GET', '/admin/livreurs'), Livreur.fromJson);

  Future<List<Livreur>> enregistrerLivreur(
      String? id, String nom, String telephone, String motDePasse) async {
    final corps = {
      'nom': nom,
      'telephone': telephone,
      if (motDePasse.isNotEmpty) 'mot_de_passe': motDePasse,
    };
    return _liste(
        id == null
            ? await _appel('POST', '/admin/livreurs', corps: corps)
            : await _appel('PUT', '/admin/livreurs/$id', corps: corps),
        Livreur.fromJson);
  }

  Future<void> activer(String id, bool actif) =>
      _appel('POST', '/admin/utilisateurs/$id/actif', corps: {'actif': actif});
}
