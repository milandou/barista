import 'dart:convert';

import 'package:barista_livreur/services/livreur_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Serveur en mémoire : mêmes chemins et mêmes réponses que le backend.
class FauxServeur {
  final List<(String, String, dynamic)> recus = [];
  bool horsLigne = false;

  /// Le code est vérifié mais la réponse se perd en route.
  bool reponsePerdue = false;
  bool sessionValide = true;
  int essais = 0;
  int attente = 0;
  static const code = '123456';
  int maintenant = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  late final livraisons = <Map<String, dynamic>>[
    commande('CMD-AAAA1111', 'en_livraison'),
    commande('CMD-BBBB2222', 'en_preparation', quartier: 'Moungali'),
    commande('CMD-CCCC3333', 'confirmee', quartier: 'Bacongo'),
    commande('CMD-DDDD4444', 'livree', quartier: 'Talangaï'),
  ];

  Map<String, dynamic> commande(String ref, String statut,
      {String quartier = 'Quartier du Grand Marché, Poto-Poto'}) {
    final finie = statut == 'livree' || statut == 'annulee';
    return {
      'reference': ref,
      'date': maintenant - 600,
      'statut': statut,
      'lignes': [
        {
          'nom': 'Cappuccino Double Crème Vanille',
          'format': 'Moyen',
          'volume': '25 cl',
          'visuel': 'cappuccino',
          'image': null,
          'prix_unitaire': 3800,
          'quantite': 2
        },
        {
          'nom': 'Croissant',
          'format': 'Pièce',
          'volume': '1 pièce',
          'visuel': 'croissant',
          'image': null,
          'prix_unitaire': 1000,
          'quantite': 1
        }
      ],
      'sous_total': 8600,
      'frais_livraison': 0,
      'total': 8600,
      'paiement': ref.startsWith('CMD-B') ? 'mobile_money' : 'especes',
      'adresse': {
        'libelle': 'Maison',
        'quartier': quartier,
        'detail': finie ? '' : 'Près de la pharmacie, portail bleu',
        'telephone': finie ? '' : '060000009'
      },
      'note': finie ? '' : 'Sonner deux fois, merci',
      'client': {
        'nom': 'Client au nom particulièrement long',
        'telephone': finie ? '' : '060000001'
      },
      'pin_attente': statut == 'en_livraison' ? attente : 0,
      'evenements': [
        {'statut': 'confirmee', 'date': maintenant - 600},
        if (statut != 'confirmee') {'statut': statut, 'date': maintenant - 60},
      ],
    };
  }

  static bool _active(Map<String, dynamic> c) =>
      c['statut'] != 'livree' && c['statut'] != 'annulee';

  LivreurApi api() =>
      LivreurApi('http://serveur.test/api/', MockClient(_recevoir));

  dynamic dernier(String methode, String chemin) =>
      recus.lastWhere((r) => r.$1 == methode && r.$2 == chemin).$3;
  int combien(String chemin) => recus.where((r) => r.$2 == chemin).length;

  void changer(String ref, String statut) {
    final i = livraisons.indexWhere((c) => c['reference'] == ref);
    livraisons[i] = commande(ref, statut,
        quartier: (livraisons[i]['adresse'] as Map)['quartier'] as String);
  }

  Future<http.Response> _recevoir(http.Request q) async {
    if (horsLigne) throw http.ClientException('hors ligne');
    final chemin = q.url.path.replaceFirst('/api', '');
    final corps = q.body.isEmpty ? null : jsonDecode(q.body);
    recus.add((q.method, chemin, corps));
    http.Response rep(Object? j, [int code = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(j)), code);
    http.Response refus(int http, String code, String message,
            [Map<String, dynamic> plus = const {}]) =>
        rep({'erreur': code, 'message': message, ...plus}, http);

    if (chemin == '/livreur/connexion') {
      return corps['mot_de_passe'] == 'bon-mot-de-passe'
          ? rep({
              'jeton': 'j',
              'utilisateur': {'nom': 'Livreur A', 'telephone': '060000002'}
            })
          : refus(401, 'identifiants_invalides',
              'Numéro ou mot de passe incorrect.');
    }
    if (!sessionValide) {
      return refus(
          401, 'session_expiree', 'Votre session a expiré. Reconnectez-vous.');
    }
    switch ((q.method, chemin.split('/').skip(1).toList())) {
      case ('GET', ['livraisons']):
        return rep(livraisons.where(_active).toList());
      case ('GET', ['livraisons', 'terminees']):
        return rep({
          'commandes': livraisons.where((c) => !_active(c)).toList(),
          'suite': false
        });
      case ('GET', ['livraisons', final ref]):
        final c = livraisons.where((c) => c['reference'] == ref).firstOrNull;
        return c == null
            ? refus(404, 'commande_introuvable',
                'Cette commande ne vous est plus attribuée.')
            : rep({...c, 'pin_attente': attente});
      case ('POST', ['livraisons', final ref, 'depart']):
        changer(ref, 'en_livraison');
        return rep(livraisons.firstWhere((c) => c['reference'] == ref));
      case ('POST', ['livraisons', final ref, 'valider']):
        if (corps['pin'] != code) {
          essais++;
          if (essais >= 5) attente = 900;
          return refus(422, 'pin_incorrect', 'Code incorrect.',
              {'essais_restants': 5 - essais});
        }
        changer(ref, 'livree');
        if (reponsePerdue) throw http.ClientException('coupure');
        return rep({'reference': ref, 'statut': 'livree', 'livree_le': 0});
      case ('GET', ['livreur', 'bilan']):
        final n = livraisons.where((c) => c['statut'] == 'livree').length;
        return rep({
          'livrees_jour': n,
          'encaisse_jour': {'especes': 8600 * n, 'mobile_money': 2500},
          'livrees_total': 40 + n
        });
      case ('PUT', ['livreur', 'mot_de_passe']):
        return rep({'ok': true});
      case ('POST', ['auth', 'deconnexion']):
        return rep({'ok': true});
    }
    return refus(404, 'route_introuvable', '${q.method} $chemin');
  }
}
