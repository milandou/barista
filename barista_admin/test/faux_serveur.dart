import 'dart:convert';

import 'package:barista_admin/services/admin_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Serveur en mémoire : mêmes chemins et mêmes réponses que le backend.
class FauxServeur {
  final List<(String, String, dynamic)> recus = [];
  bool horsLigne = false;
  List<int>? photo;
  bool sessionValide = true;
  int maintenant = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  late final List<Map<String, dynamic>> commandes = [
    commande('CMD-AAAA1111', 'confirmee'),
    commande('CMD-BBBB2222', 'en_preparation'),
    commande('CMD-CCCC3333', 'en_livraison', livreur: true),
    commande('CMD-DDDD4444', 'livree', livreur: true),
  ];

  Map<String, dynamic> commande(String ref, String statut,
          {bool livreur = false}) =>
      {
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
          }
        ],
        'sous_total': 7600,
        'frais_livraison': 1000,
        'total': 8600,
        'paiement': 'mobile_money',
        'adresse': {
          'libelle': 'Maison',
          'quartier': 'Quartier du Grand Marché, Poto-Poto',
          'detail': 'Près de la pharmacie, portail bleu au fond de la ruelle',
          'telephone': '060000009'
        },
        'note': 'Sans sucre, merci',
        'livreur': livreur ? {'nom': 'Livreur A', 'telephone': '0611'} : null,
        'livreur_id': livreur ? 'l1' : null,
        'client': {
          'id': 'c1',
          'nom': 'Client au nom particulièrement long',
          'telephone': '060000001'
        },
        'pin_bloque': statut == 'en_livraison',
        'evenements': [
          {'statut': 'confirmee', 'date': maintenant - 600},
          if (statut != 'confirmee')
            {'statut': statut, 'date': maintenant - 60},
        ],
      };

  final livreurs = <Map<String, dynamic>>[
    {
      'id': 'l1',
      'nom': 'Livreur A',
      'telephone': '0611',
      'email': '',
      'actif': true,
      'date': 0,
      'en_cours': 1,
      'livrees': 4
    },
    {
      'id': 'l2',
      'nom': 'Livreur B',
      'telephone': '0622',
      'email': '',
      'actif': false,
      'date': 0,
      'en_cours': 0,
      'livrees': 0
    },
  ];

  final categories = [
    {'id': 'chaud', 'nom': 'Cafés chauds', 'icone': 'chaud'},
    {'id': 'pack', 'nom': 'Packs', 'icone': 'pack'},
  ];

  late final produits = <Map<String, dynamic>>[
    {
      'id': 'cappuccino',
      'nom': 'Cappuccino',
      'marque': 'Barista',
      'categorie': 'chaud',
      'description': 'Mousse légère',
      'notes': ['Doux', 'Cacao'],
      'visuel': 'cappuccino',
      'image': null,
      'commandes': 3,
      'nouveau': true,
      'remise': 15,
      'disponible': true,
      'formats': [
        {
          'id': 'f1',
          'nom': 'Moyen',
          'volume': '25 cl',
          'unites': 1,
          'prix': 3800,
          'disponible': true
        }
      ],
      'contenu': [],
    },
    {
      'id': 'pack-matin',
      'nom': 'Pack Matin',
      'marque': 'Barista',
      'categorie': 'pack',
      'description': '',
      'notes': [],
      'visuel': 'pack_matin',
      'image': null,
      'commandes': 0,
      'nouveau': false,
      'remise': 0,
      'disponible': false,
      'formats': [
        {
          'id': 'f2',
          'nom': 'Pack',
          'volume': '2 boissons',
          'unites': 1,
          'prix': 7000,
          'disponible': true
        }
      ],
      'contenu': [
        {'format_id': 'f1', 'nom': 'Cappuccino 25 cl', 'quantite': 2}
      ],
    },
  ];

  Map<String, dynamic> reglages = {
    'happy_hour': {
      'actif': true,
      'debut': 15,
      'fin': 17,
      'remise': 20,
      'categories': ['chaud']
    },
    'frais_livraison': 1000,
  };

  late final bannieres = <Map<String, dynamic>>[
    banniere('b1', 'Nouveau : Cappuccino crémeux', 'produit', 'cappuccino'),
    banniere('b2', 'Happy Hour', 'happy_hour', ''),
  ];

  Map<String, dynamic> banniere(
          String id, String titre, String type, String cible) =>
      {
        'id': id,
        'image': 'assets/images/banner.webp',
        'sur_titre': '',
        'titre': titre,
        'badge': '',
        'bouton': '',
        'lien_type': type,
        'lien_id': cible,
        'actif': true,
      };

  AdminApi api() => AdminApi('http://test/api', MockClient(_repondre));

  dynamic dernier(String methode, String chemin) =>
      recus.lastWhere((r) => r.$1 == methode && r.$2 == chemin).$3;

  Future<http.Response> _repondre(http.Request q) async {
    if (horsLigne) throw http.ClientException('hors ligne');
    final chemin = q.url.path.replaceFirst('/api', '');
    final corps = q.headers['content-type']?.contains('json') ?? false
        ? jsonDecode(q.body) as dynamic
        : null;
    recus.add((q.method, chemin, corps));
    http.Response ok(Object j, [int code = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(j)), code);
    http.Response erreur(int code, String c, String m) =>
        ok({'erreur': c, 'message': m}, code);

    if (chemin == '/admin/connexion') {
      return corps['mot_de_passe'] == 'bon-mot-de-passe'
          ? ok({
              'jeton': 'jeton',
              'utilisateur': {
                'nom': 'Gérante',
                'telephone': '0600',
                'email': ''
              }
            })
          : erreur(401, 'identifiants', 'Numéro ou mot de passe incorrect.');
    }
    if (!sessionValide || q.headers['Authorization'] != 'Bearer jeton') {
      return erreur(401, 'session_expiree', 'Session expirée.');
    }
    final p = q.url.pathSegments.skip(1).toList(); // admin, …
    switch ((q.method, p)) {
      case (_, ['auth', 'deconnexion']):
        return ok({});
      case ('GET', ['admin', 'tableau']):
        final jour = DateTime.now();
        return ok({
          'semaine': [
            for (var i = 6; i >= 0; i--)
              {
                'date': DateTime(jour.year, jour.month, jour.day - i)
                    .toIso8601String()
                    .substring(0, 10),
                'encaisse': i == 3 ? 0 : (7 - i) * 12600,
                'livrees': 7 - i,
                'commandes': 8 - i
              }
          ],
          'meilleurs': [
            {
              'id': 'cappuccino',
              'nom': 'Cappuccino',
              'visuel': 'cappuccino',
              'image': null,
              'quantite': 12
            }
          ],
        });
      case ('GET', ['admin', 'commandes']):
        final f = q.url.queryParameters;
        bool active(Map<String, dynamic> c) =>
            c['statut'] != 'livree' && c['statut'] != 'annulee';
        return ok({
          'commandes': [
            for (final c in commandes)
              if (f['statut'] == null ||
                  (f['statut'] == 'actives') == active(c))
                c
          ],
          'suite': false
        });
      case ('GET', ['admin', 'commandes', final ref]):
        return ok(commandes.firstWhere((c) => c['reference'] == ref));
      case ('POST', ['admin', 'commandes', final ref, final action]):
        final c = commandes.firstWhere((c) => c['reference'] == ref);
        if (action == 'statut') c['statut'] = corps['statut'];
        if (corps['livreur_id'] != null) {
          c['livreur_id'] = corps['livreur_id'];
          c['livreur'] = {'nom': 'Livreur A', 'telephone': '0611'};
        }
        return ok(c);
      case ('GET', ['admin', 'catalogue']):
        return ok({'categories': categories, 'produits': produits});
      case ('PUT', ['admin', 'produits', final id]):
        final i = produits.indexWhere((x) => x['id'] == id);
        produits[i] = {...produits[i], ...corps as Map<String, dynamic>};
        for (final a in produits[i]['contenu'] as List) {
          a['nom'] = 'Cappuccino 25 cl';
        }
        return ok(produits[i]);
      case ('POST', ['admin', 'produits', final id, 'disponible']):
        final x = produits.firstWhere((x) => x['id'] == id);
        x['disponible'] = corps['disponible'];
        return ok(x);
      case ('POST', ['admin', 'produits', final id, 'photo']):
        photo = q.bodyBytes;
        final x = produits.firstWhere((x) => x['id'] == id);
        return ok(x);
      case ('POST', ['admin', 'produits']):
        final n = {...corps as Map<String, dynamic>, 'id': 'neuf'};
        n.addAll({'image': null, 'commandes': 0});
        for (final f in n['formats'] as List) {
          f['id'] = 'neuf-1';
        }
        produits.add(n);
        return ok(n, 201);
      case ('GET', ['admin', 'bannieres']):
        return ok(bannieres);
      case ('POST', ['admin', 'bannieres', 'ordre']):
        final ids = corps['ids'] as List;
        bannieres.sort(
            (a, b) => ids.indexOf(a['id']).compareTo(ids.indexOf(b['id'])));
        return ok(bannieres);
      case ('POST', ['admin', 'bannieres', final id, 'photo']):
        photo = q.bodyBytes;
        final x = bannieres.firstWhere((x) => x['id'] == id);
        x['image'] = 'assets/images/banner2.webp';
        return ok(x);
      case ('POST', ['admin', 'bannieres']):
        bannieres
            .add({...corps as Map<String, dynamic>, 'id': 'b3', 'image': null});
        return ok(bannieres.last, 201);
      case ('PUT', ['admin', 'bannieres', final id]):
        final x = bannieres.firstWhere((x) => x['id'] == id);
        return ok(x..addAll(corps as Map<String, dynamic>));
      case ('DELETE', ['admin', 'bannieres', final id]):
        bannieres.removeWhere((x) => x['id'] == id);
        return ok({'ok': true});
      case ('GET', ['admin', 'reglages']):
        return ok(reglages);
      case ('PUT', ['admin', 'reglages']):
        return ok(reglages = corps as Map<String, dynamic>);
      case ('GET', ['admin', 'livreurs']):
        return ok(livreurs);
      case ('POST', ['admin', 'livreurs']):
        livreurs.add({
          ...livreurs.last,
          'id': 'l3',
          'nom': corps['nom'],
          'telephone': corps['telephone'],
          'actif': true
        });
        return ok(livreurs, 201);
      case ('DELETE', ['admin', 'categories', _]):
        return erreur(409, 'categorie_utilisee',
            'Cette catégorie contient encore des produits.');
      case ('GET', ['admin', 'clients']):
        return ok({
          'clients': [
            {
              'id': 'c1',
              'nom': 'Client au nom particulièrement long',
              'telephone': '060000001',
              'email': 'client.test@example.com',
              'actif': true,
              'date': maintenant,
              'commandes': 4,
              'depense': 34400
            }
          ],
          'suite': false
        });
    }
    return erreur(404, 'introuvable', 'Introuvable : ${q.method} $chemin');
  }
}
