import 'package:barista_livreur/screens/code_client.dart';
import 'package:barista_livreur/screens/connexion.dart';
import 'package:barista_livreur/widgets/communs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'faux_serveur.dart';
import 'outils.dart';

Future<void> ouvrirCode(WidgetTester t) async {
  await toucher(t, find.text('Saisir le code').first);
  expect(find.byType(CodeClientScreen), findsOneWidget);
}

bool confirmable(WidgetTester t) =>
    t
        .widget<BoutonPrincipal>(
            find.widgetWithText(BoutonPrincipal, 'Confirmer la remise'))
        .onPressed !=
    null;

void main() {
  testWidgets('Un mauvais mot de passe est refusé avec un message', (t) async {
    await demarrer(t);
    await t.enterText(champ('Téléphone'), '060000002');
    await t.enterText(champ('Mot de passe'), 'mauvais');
    await toucher(t, find.text('Se connecter'));
    expect(find.text('Numéro ou mot de passe incorrect.'), findsOneWidget);
    expect(find.byType(ConnexionScreen), findsOneWidget);
    await fermer(t);
  });

  testWidgets('De la boutique à la remise', (t) async {
    await demarrer(t);
    await connecter(t);
    // La plus urgente en tête ; celle que la boutique n'a pas préparée n'a
    // pas d'action.
    expect(find.text('En route'), findsWidgets);
    await toucher(t, find.text('J\'ai récupéré la commande'));
    expect(find.textContaining('vous avez 3 articles'), findsOneWidget);
    await toucher(t, find.text('Partir'));
    expect(serveur.combien('/livraisons/CMD-BBBB2222/depart'), 1);
    expect(find.text('Saisir le code', skipOffstage: false), findsNWidgets(2));

    await ouvrirCode(t);
    expect(find.text(fcfa(8600)), findsOneWidget);
    await taperCode(t, '12345');
    expect(confirmable(t), isFalse);
    await taperCode(t, '6');
    await toucher(t, find.text('Confirmer la remise'));
    expect(serveur.dernier('POST', '/livraisons/CMD-AAAA1111/valider'),
        {'pin': FauxServeur.code});
    expect(find.text('Livraison terminée'), findsOneWidget);
    await toucher(t, find.text('Voir les 2 livraisons restantes'));
    expect(find.textContaining('n\'est plus à livrer'), findsNothing);

    await onglet(t, 'Historique');
    expect(find.text('2 livraisons terminées'), findsOneWidget);
    expect(find.text(fcfa(17200)), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Code erroné puis blocage avec compte à rebours', (t) async {
    await demarrer(t);
    await connecter(t);
    await ouvrirCode(t);
    await taperCode(t, '000000');
    await toucher(t, find.text('Confirmer la remise'));
    expect(find.text('Code incorrect. Encore 4 essais.'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await taperCode(t, '000000');
      await toucher(t, find.text('Confirmer la remise'));
    }
    expect(find.text('Code incorrect. Dernier essai avant blocage.'),
        findsOneWidget);
    await taperCode(t, '000000');
    await toucher(t, find.text('Confirmer la remise'));
    expect(find.textContaining('Réessayez dans 1'), findsOneWidget);
    await taperCode(t, FauxServeur.code);
    expect(confirmable(t), isFalse);
    expect(serveur.combien('/livraisons/CMD-AAAA1111/valider'), 5);
    await fermer(t);
  });

  testWidgets('Réseau coupé : le code reste, puis la remise est reconnue',
      (t) async {
    await demarrer(t);
    await connecter(t);
    await ouvrirCode(t);
    await taperCode(t, FauxServeur.code);
    serveur.horsLigne = true;
    await toucher(t, find.text('Confirmer la remise'));
    expect(find.textContaining('Connexion impossible'), findsOneWidget);
    expect(confirmable(t), isTrue);
    // Cette fois le serveur valide, mais sa réponse se perd.
    serveur
      ..horsLigne = false
      ..reponsePerdue = true;
    await toucher(t, find.text('Confirmer la remise'));
    expect(find.text('Livraison terminée'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('Appeler le client et ouvrir l\'itinéraire', (t) async {
    final lanceur = FauxLanceur();
    UrlLauncherPlatform.instance = lanceur;
    await demarrer(t);
    await connecter(t);
    await toucher(t, find.text('Appeler'));
    await toucher(t, find.text('Itinéraire'));
    expect(lanceur.ouvertes.first, 'tel:060000009');
    expect(
        lanceur.ouvertes.last, startsWith('geo:0,0?q=Quartier%20du%20Grand'));

    await toucher(t, find.textContaining('Grand Marché'));
    expect(find.text('Sonner deux fois, merci'), findsOneWidget);
    await toucher(t, find.bySemanticsLabel('Appeler le 060000001'));
    expect(lanceur.ouvertes.last, 'tel:060000001');
    await fermer(t);
  });

  testWidgets('Nouvelle livraison annoncée, annulation signalée', (t) async {
    await demarrer(t);
    await connecter(t);
    serveur.livraisons
        .add(serveur.commande('CMD-EEEE5555', 'confirmee', quartier: 'Ouenzé'));
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.text('Nouvelle livraison : Ouenzé'), findsOneWidget);

    await toucher(t, find.textContaining('Grand Marché').first);
    serveur.changer('CMD-AAAA1111', 'annulee');
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.textContaining('CMD-AAAA1111 n\'est plus'), findsOneWidget);
    expect(find.textContaining('Rapportez les articles'), findsOneWidget);
    expect(find.text('Saisir le code'), findsNothing);
    await fermer(t);
  });

  testWidgets('Commande confiée à un autre pendant la consultation', (t) async {
    await demarrer(t);
    await connecter(t);
    await toucher(t, find.textContaining('Grand Marché').first);
    serveur.livraisons.removeWhere((c) => c['reference'] == 'CMD-AAAA1111');
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.text('Plus à livrer'), findsOneWidget);
    // L'adresse du client disparaît avec elle.
    expect(find.textContaining('portail bleu'), findsNothing);
    expect(find.text('Saisir le code'), findsNothing);
    await fermer(t);
  });

  testWidgets('Hors ligne : la liste reste lisible ; session refusée : retour',
      (t) async {
    await demarrer(t);
    await connecter(t);
    serveur.horsLigne = true;
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.byType(BandeauHorsLigne), findsOneWidget);
    expect(find.textContaining('Grand Marché'), findsOneWidget);
    serveur
      ..horsLigne = false
      ..sessionValide = false;
    await t.pump(const Duration(seconds: 10));
    await attendre(t);
    expect(find.byType(ConnexionScreen), findsOneWidget);
    await fermer(t);
  });
}
