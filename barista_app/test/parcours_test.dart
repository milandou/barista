import 'dart:io';

import 'package:barista_app/main.dart';
import 'package:barista_app/managers/catalogue_manager.dart';
import 'package:barista_app/managers/panier_manager.dart';
import 'package:barista_app/managers/utilisateur_manager.dart';
import 'package:barista_app/screens/navigation_principale.dart';
import 'package:barista_app/services/api_demo.dart';
import 'package:barista_app/services/barista_api.dart';
import 'package:barista_app/widgets/carte_produit.dart';
import 'package:barista_app/widgets/communs.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Parcours client complet, de la connexion à la remise de la commande.
void main() {
  var heure = DateTime(2026, 1, 5, 10);

  Future<void> passer(WidgetTester t, [int ms = 700]) async {
    for (var i = 0; i < ms ~/ 50; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> parcours(WidgetTester t) async {
    /// Fait défiler jusqu'à l'élément : les listes ne construisent que le visible.
    Future<void> montrer(Finder f) async {
      final centre = t.view.physicalSize.center(Offset.zero);
      for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
        await t.dragFrom(centre, const Offset(0, -150));
        await passer(t, 200);
      }
      expect(f, findsWidgets);
    }

    Future<void> toucher(Finder f) async {
      await montrer(f);
      await t.ensureVisible(f.first);
      await passer(t, 200);
      await t.tap(f.first);
      await passer(t);
    }

    Future<void> saisir(String label, String v) async {
      await t.enterText(
          find.descendant(
              of: find.widgetWithText(ChampTexte, label),
              matching: find.byType(TextFormField)),
          v);
      await passer(t, 400); // défilement automatique vers le champ
    }

    await t.pumpWidget(const BaristaApp());
    await t.pump(const Duration(seconds: 7));
    await passer(t);

    // Champs vides refusés, puis connexion.
    await toucher(find.text('Se connecter'));
    expect(find.text('Veuillez saisir votre mot de passe'), findsOneWidget);
    await saisir('Téléphone', '061234567');
    await saisir('Mot de passe', 'secret1');
    await toucher(find.text('Se connecter'));
    await passer(t, 1500);
    expect(find.byType(NavigationPrincipale), findsOneWidget);
    expect(find.text('Que voulez-vous boire ?'), findsOneWidget);

    // Fiche produit et ajout au panier.
    await toucher(find.text('Produits').last);
    await toucher(find.byType(CarteProduit).hitTestable());
    await toucher(find.byType(BoutonPrincipal).last);
    await passer(t, 1200);
    expect(PanierManager.instance.totalArticles, 1);
    navigateur.currentState!.pop();
    await passer(t);

    // Panier, adresse, paiement, confirmation.
    await toucher(find.bySemanticsLabel(RegExp('^Panier, 1 article')));
    expect(find.text('Panier'), findsOneWidget);
    await toucher(find.byType(BoutonPrincipal).last);
    expect(find.text('Finaliser la commande'), findsOneWidget);
    await toucher(find.text('Ajouter une adresse'));
    await saisir('Quartier', 'Centre');
    await saisir('Rue et repères', 'Rue 12, portail bleu');
    await toucher(find.text('Enregistrer l\'adresse'));
    await toucher(find.text('Mobile Money'));
    await toucher(find.text('Confirmer'));
    await passer(t, 1500);
    expect(find.text('Commande confirmée'), findsOneWidget);
    expect(find.text('Votre code de remise'), findsOneWidget);
    expect(PanierManager.instance.estVide, isTrue);

    // Suivi, puis remise avec le code.
    await toucher(find.text('Suivre ma commande'));
    expect(find.text('Suivi de commande'), findsOneWidget);
    heure = heure.add(const Duration(minutes: 2));
    await passer(t, 11000);
    await toucher(find.text('Démo : simuler la remise au livreur'));
    await t.drag(find.byType(Scrollable).last, const Offset(0, 3000));
    await passer(t);
    expect(find.text('Remise confirmée par code'), findsOneWidget);
    expect(find.text('Votre code de remise'), findsNothing);
    await montrer(find.text('Votre livreur'));

    // Historique et déconnexion.
    navigateur.currentState!.pop();
    await passer(t);
    await toucher(find.text('Historique'));
    expect(find.text('Commander à nouveau').hitTestable(), findsOneWidget);
    await toucher(find.text('Profil').last);
    await toucher(find.text('Se déconnecter'));
    await toucher(find.text('Se déconnecter').last);
    await passer(t);
    expect(find.text('Connexion'), findsOneWidget);
    expect(UtilisateurManager.instance.connecte, isFalse);
  }

  // Vraie police : celle des tests, bien plus large, fausserait la mise en page.
  setUpAll(() async {
    final police = FontLoader('Inter');
    for (final f in ['sfsimple', 'sfbold']) {
      police.addFont(
          File('assets/fonts/$f.OTF').readAsBytes().then(ByteData.sublistView));
    }
    await police.load();
  });

  setUp(() {
    rootBundle.clear(); // sinon le cache garde un Future du test précédent
    SharedPreferences.setMockInitialValues({});
    heure = DateTime(2026, 1, 5, 10);
    CatalogueManager.instance.horloge = () => heure;
    BaristaApi.instance = ApiDemo(
        latence: const Duration(milliseconds: 20), horloge: () => heure);
    PanierManager.instance.vider();
    UtilisateurManager.instance.oublier();
  });

  for (final (nom, taille, texte) in [
    ('téléphone courant', const Size(390, 844), 1.0),
    ('petit téléphone, texte agrandi', const Size(320, 568), 1.5),
    ('tablette', const Size(900, 1200), 1.0),
  ]) {
    testWidgets('parcours complet : $nom', (t) async {
      final poignee = t.ensureSemantics();
      t.view.physicalSize = taille;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = texte;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await parcours(t);
      poignee.dispose();
    });
  }
}
