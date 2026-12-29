import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils.dart';

void main() {
  // Aucun débordement : petit téléphone, grands caractères, tablette.
  for (final (nom, taille, texte) in [
    ('petit écran', const Size(320, 568), 1.0),
    ('grands caractères', const Size(360, 740), 1.6),
    ('tablette', const Size(1024, 768), 1.0),
  ]) {
    testWidgets('Tous les écrans tiennent : $nom', (t) async {
      await demarrer(t, taille: taille, texte: texte);
      await connecter(t);
      Future<void> parcourir() async {
        for (final d in [-500.0, -900.0, 1600.0]) {
          final l = find.byType(Scrollable).hitTestable();
          final v = l.evaluate().where((e) =>
              (e.widget as Scrollable).axisDirection == AxisDirection.down &&
              e.size!.height > 200);
          if (v.isEmpty) return;
          await t.drag(find.byWidget(v.last.widget), Offset(0, d),
              warnIfMissed: false);
          await attendre(t);
        }
      }

      Future<void> retour() => toucher(t, find.bySemanticsLabel('Retour'));

      await parcourir();
      await onglet(t, 'Commandes');
      await parcourir();
      await toucher(t, find.textContaining('CMD-AAAA1111'));
      await parcourir();
      await retour();
      await toucher(t, find.text('Terminées'));
      await parcourir();
      await onglet(t, 'Produits');
      await parcourir();
      await toucher(t, find.text('Cappuccino').first);
      await parcourir();
      await retour();
      await onglet(t, 'Comptes');
      await toucher(t, find.text('Livreur A'));
      await parcourir();
      await retour();
      await toucher(t, find.text('Clients'));
      await toucher(t, find.textContaining('Client au nom').first);
      await parcourir();
      await retour();
      await onglet(t, 'Réglages');
      await toucher(t, find.text('Carrousel d\'accueil'));
      await parcourir();
      await toucher(t, find.text('Ouvre : Cappuccino'));
      await parcourir();
      await retour();
      await retour();
      await toucher(t, find.text('Happy Hour et livraison'));
      await parcourir();
      await retour();
      await toucher(t, find.text('Catégories'));
      await toucher(t, find.text('Packs').last);
      await toucher(t, find.text('Supprimer'));
      await toucher(t, find.text('Supprimer').last);
      expect(find.textContaining('contient encore'), findsOneWidget);
      await t.binding.handlePopRoute();
      await attendre(t);
      await retour();
      await toucher(t, find.text('Mot de passe'));
      await parcourir();
      await fermer(t);
    });
  }
}
