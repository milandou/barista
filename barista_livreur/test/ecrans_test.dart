import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'faux_serveur.dart';
import 'outils.dart';

void main() {
  // Aucun débordement : petit téléphone, grands caractères, paysage, tablette.
  for (final (nom, taille, texte) in [
    ('petit écran', const Size(320, 568), 1.0),
    ('grands caractères', const Size(360, 740), 1.6),
    ('paysage', const Size(740, 360), 1.0),
    ('tablette', const Size(1024, 768), 1.0),
  ]) {
    testWidgets('Tous les écrans tiennent : $nom', (t) async {
      await demarrer(t, taille: taille, texte: texte);
      await connecter(t);
      Future<void> parcourir() async {
        for (final d in [-500.0, -900.0, 1600.0]) {
          final v = find.byType(Scrollable).hitTestable().evaluate().where(
              (e) =>
                  (e.widget as Scrollable).axisDirection ==
                      AxisDirection.down &&
                  e.size!.height > 150);
          if (v.isEmpty) return;
          await t.drag(find.byWidget(v.last.widget), Offset(0, d),
              warnIfMissed: false);
          await attendre(t);
        }
      }

      /// En paysage, les listes ne construisent que ce qui est proche.
      Future<void> trouver(Finder f) async {
        final liste = find.byType(ListView).hitTestable().last;
        for (var i = 0; i < 10 && f.evaluate().isEmpty; i++) {
          await t.drag(liste, const Offset(0, -80), warnIfMissed: false);
          await attendre(t);
        }
        await toucher(t, f.first);
      }

      Future<void> retour() => toucher(t, find.bySemanticsLabel('Retour'));

      await parcourir();
      await trouver(find.textContaining('Grand Marché'));
      await parcourir();
      await toucher(t, find.text('Saisir le code').last);
      await parcourir();
      for (final c in FauxServeur.code.split('')) {
        await toucher(t, find.byKey(ValueKey('touche $c')));
      }
      await toucher(t, find.text('Confirmer la remise'));
      await toucher(t, find.textContaining('Voir les 2'));
      await onglet(t, 'Historique');
      await parcourir();
      await trouver(find.textContaining('Talangaï'));
      await parcourir();
      await retour();
      await onglet(t, 'Compte');
      await parcourir();
      await trouver(find.text('Mot de passe'));
      await parcourir();
      await retour();
      await trouver(find.text('Se déconnecter'));
      expect(find.textContaining('encore 2 livraisons'), findsOneWidget);
      await toucher(t, find.text('Se déconnecter').last);
      expect(find.text('Connexion'), findsOneWidget);
      await fermer(t);
    });
  }
}
