import 'dart:convert';
import 'dart:io';

import 'package:barista_app/managers/catalogue_manager.dart';
import 'package:barista_app/models/produit.dart';
import 'package:barista_app/screens/accueil.dart';
import 'package:barista_app/screens/produits.dart';
import 'package:barista_app/widgets/carte_banniere.dart';
import 'package:barista_app/widgets/communs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Le carrousel suit ce que l'administration a enregistré.
void main() {
  final m = CatalogueManager.instance;
  Map<String, dynamic> depart() => {
        ...jsonDecode(
                File('assets/data/catalogue_demo.json').readAsStringSync())
            as Map<String, dynamic>,
        'livraison': {'frais': 0},
        'paiements': <dynamic>[],
      };

  Future<List<CarteBanniere>> afficher(
      WidgetTester t, Map<String, dynamic> json) async {
    // Écran très large : les bannières voisines sont construites aussi.
    t.view.physicalSize = const Size(900, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    m.catalogue = Catalogue.fromJson(json);
    await t.pumpWidget(
        MaterialApp(home: Scaffold(body: AccueilScreen(key: UniqueKey()))));
    await t.pump(const Duration(seconds: 1));
    final vues = <String, CarteBanniere>{};
    for (var i = 0; i < 4; i++) {
      for (final c in t.widgetList<CarteBanniere>(
          find.byType(CarteBanniere, skipOffstage: false))) {
        vues[c.titre] = c;
      }
      await t.pump(const Duration(seconds: 6)); // défilement automatique
      await t.pump(const Duration(seconds: 1));
    }
    return vues.values.toList();
  }

  setUp(() => m.horloge = () => DateTime(2026, 1, 5, 10));
  tearDown(() {
    m.horloge = DateTime.now;
    m.catalogue = null;
  });

  testWidgets('textes vides : prix du produit et horaires du moment',
      (t) async {
    final l = {for (final b in await afficher(t, depart())) b.titre: b};
    final macchiato = m.trouver('macchiato')!;
    expect(l['Café du jour : Macchiato']!.badge,
        fcfa(m.prixDe(macchiato, macchiato.formatParDefaut)));
    expect(l['Happy Hour']!.surTitre, 'Tous les jours, de 15 h à 17 h');
    expect(l['Happy Hour']!.badge, '-20 %');
    expect(l, hasLength(3));
  });

  testWidgets('les textes et la photo de l\'administration sont repris',
      (t) async {
    final j = depart();
    j['bannieres'] = [
      {
        'id': 'b1',
        'image': 'https://exemple.test/photos/a.jpg',
        'sur_titre': 'Dès 7 h',
        'titre': 'Tous nos packs du matin à emporter',
        'badge': 'Offre',
        'bouton': '',
        'lien_type': 'categorie',
        'lien_id': 'pack'
      },
    ];
    final b = (await afficher(t, j)).single;
    expect(b.badge, 'Offre');
    expect(b.surTitre, 'Dès 7 h');
    expect(b.bouton, 'Découvrir');
    expect(b.image, isA<NetworkImage>());
    await t.tap(find.byType(CarteBanniere).first);
    expect(ProduitsScreen.filtres.value.categorie, 'pack');
  });

  testWidgets('une bannière sans objet disparaît, le carrousel vide aussi',
      (t) async {
    final j = depart();
    j['happy_hour'] = {'debut': 0, 'fin': 0, 'remise': 0, 'categories': []};
    (j['produits'] as List).removeWhere((p) => p['id'] == 'mocha');
    expect((await afficher(t, j)).single.titre, 'Café du jour : Macchiato');
    // API pas encore mise à jour : pas de bannières, mais l'accueil s'ouvre.
    expect(await afficher(t, j..remove('bannieres')), isEmpty);
  });

  testWidgets('boutique en cours de remplissage : catégories sans produit',
      (t) async {
    final j = depart();
    j['produits'] = <dynamic>[];
    j['happy_hour'] = {'debut': 0, 'fin': 0, 'remise': 0, 'categories': []};
    j['categories'] = [
      for (final (i, nom) in const [
        'LAIT',
        'CAFÉ ET BOISSONS CHAUDES',
        'BOISSONS RAFRAÎCHISSANTES',
        'BOISSONS PROTÉINÉES'
      ].indexed)
        {'id': 'c-$i', 'nom': nom, 'icone': 'chaud'}
    ];
    expect(await afficher(t, j), isEmpty);
    t.view.physicalSize = const Size(320, 640);
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    expect(find.text('LAIT'), findsWidgets);
  });
}
