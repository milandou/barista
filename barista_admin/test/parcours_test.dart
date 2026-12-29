import 'dart:io';

import 'package:barista_admin/screens/connexion.dart';
import 'package:barista_admin/screens/edition_produit.dart';
import 'package:barista_admin/widgets/communs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'outils.dart';

void main() {
  testWidgets('Un mauvais mot de passe est refusé avec un message', (t) async {
    await demarrer(t);
    await t.enterText(champ('Téléphone'), '060000003');
    await t.enterText(champ('Mot de passe'), 'mauvais');
    await toucher(t, find.text('Se connecter'));
    expect(find.text('Numéro ou mot de passe incorrect.'), findsOneWidget);
    expect(find.byType(ConnexionScreen), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Préparer puis confier une commande à un livreur', (t) async {
    await demarrer(t);
    await connecter(t);
    expect(find.text('3 commandes en cours'), findsOneWidget);

    await toucher(t, find.text('Préparer').first);
    expect(serveur.dernier('POST', '/admin/commandes/CMD-AAAA1111/statut'),
        {'statut': 'en_preparation'});

    await onglet(t, 'Commandes');
    await toucher(t, find.textContaining('CMD-AAAA1111'));
    expect(find.text('Sans sucre, merci'), findsOneWidget);
    await toucher(t, find.text('Confier à un livreur').last);
    // Le livreur désactivé n'est pas proposé.
    expect(find.text('Livreur B'), findsNothing);
    await toucher(t, find.text('Livreur A').last);
    expect(serveur.dernier('POST', '/admin/commandes/CMD-AAAA1111/statut'),
        {'statut': 'en_livraison', 'livreur_id': 'l1'});
    // En livraison : seul le code du client termine la commande.
    expect(find.byType(BarreBasse), findsNothing);
    await fermer(t);
  });

  testWidgets('Une nouvelle commande est annoncée', (t) async {
    await demarrer(t);
    await connecter(t);
    serveur.commandes.add(serveur.commande('CMD-EEEE5555', 'confirmee'));
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.textContaining('Nouvelle commande de'), findsOneWidget);
    expect(find.text('4 commandes en cours'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Modifier un pack conserve formats et contenu', (t) async {
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Produits');
    await toucher(t, find.text('Pack Matin'));
    expect(find.byType(EditionProduitScreen), findsOneWidget);
    await t.enterText(champ('Prix (FCFA)'), '6500');
    await toucher(t, find.text('Enregistrer'));
    final p = serveur.dernier('PUT', '/admin/produits/pack-matin') as Map;
    expect((p['formats'] as List).single, {
      'id': 'f2',
      'nom': 'Pack',
      'volume': '2 boissons',
      'unites': 1,
      'prix': 6500,
      'disponible': true
    });
    expect((p['contenu'] as List).single['format_id'], 'f1');
    expect((p['contenu'] as List).single['quantite'], 2);
    expect(p['disponible'], false);
    expect(find.byType(EditionProduitScreen), findsNothing);
    await fermer(t);
  });

  testWidgets('Un produit incomplet n\'est pas envoyé', (t) async {
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Produits');
    await toucher(t, find.bySemanticsLabel('Ajouter un produit'));
    await toucher(t, find.text('Enregistrer'));
    expect(find.text('Vérifiez les champs en rouge.'), findsOneWidget);
    expect(
        serveur.recus.any((r) => r.$1 == 'POST' && r.$2 == '/admin/produits'),
        isFalse);
    // Rien n'a été saisi : on quitte sans question.
    await toucher(t, find.bySemanticsLabel('Retour'));
    expect(find.byType(EditionProduitScreen), findsNothing);
    await fermer(t);
  });

  testWidgets('Un nouveau produit part avec sa photo', (t) async {
    final octets = File('assets/images/logo_barista.png').readAsBytesSync();
    ImagePickerPlatform.instance = FausseGalerie(octets);
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Produits');
    await toucher(t, find.bySemanticsLabel('Ajouter un produit'));
    await toucher(t, find.bySemanticsLabel('Ajouter une photo'));
    await toucher(t, find.text('Choisir dans la galerie'));
    expect(find.text('Changer la photo'), findsOneWidget);
    await t.enterText(champ('Nom'), 'Thé glacé');
    await t.enterText(champ('Nom du format'), 'Grand');
    await t.enterText(champ('Contenance'), '40 cl');
    await t.enterText(champ('Prix (FCFA)'), '2500');
    await toucher(t, find.text('Enregistrer'));
    expect(serveur.dernier('POST', '/admin/produits')['nom'], 'Thé glacé');
    expect(serveur.photo, octets);
    expect(serveur.recus.last.$2, '/admin/produits/neuf/photo');
    await fermer(t);
  });

  testWidgets('La disponibilité se change depuis la liste', (t) async {
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Produits');
    await toucher(t, find.byType(Switch).first);
    expect(serveur.dernier('POST', '/admin/produits/cappuccino/disponible'),
        {'disponible': false});
    expect(find.text('Épuisé'), findsNWidgets(2));
    await fermer(t);
  });

  testWidgets('Couper le Happy Hour garde les autres réglages', (t) async {
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Réglages');
    await toucher(t, find.text('Happy Hour et livraison'));
    await toucher(t, find.byType(Switch));
    await t.enterText(champ('Frais de livraison (FCFA)'), '500');
    await toucher(t, find.text('Enregistrer'));
    expect(serveur.reglages, {
      'happy_hour': {
        'actif': false,
        'debut': 15,
        'fin': 17,
        'remise': 20,
        'categories': ['chaud']
      },
      'frais_livraison': 500
    });
    await fermer(t);
  });

  testWidgets('Créer un livreur', (t) async {
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Comptes');
    await toucher(t, find.bySemanticsLabel('Ajouter un livreur'));
    await t.enterText(champ('Nom complet'), 'Livreur C');
    await t.enterText(champ('Téléphone'), '069999999');
    await t.enterText(champ('Mot de passe'), 'court');
    await toucher(t, find.text('Créer le compte'));
    expect(find.text('Minimum 8 caractères'), findsWidgets);
    await t.enterText(champ('Mot de passe'), 'assez-long');
    await toucher(t, find.text('Créer le compte'));
    expect(find.text('Livreur C'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Une session expirée ramène à la connexion', (t) async {
    await demarrer(t);
    await connecter(t);
    serveur.sessionValide = false;
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.byType(ConnexionScreen), findsOneWidget);
    expect(find.textContaining('session a expiré'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Hors ligne : les commandes restent, puis reviennent', (t) async {
    await demarrer(t);
    await connecter(t);
    await onglet(t, 'Commandes');
    serveur.horsLigne = true;
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.textContaining('Actualisation interrompue'), findsOneWidget);
    expect(find.textContaining('CMD-AAAA1111'), findsOneWidget);
    serveur.horsLigne = false;
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.textContaining('Actualisation interrompue'), findsNothing);
    await fermer(t);
  });
}
