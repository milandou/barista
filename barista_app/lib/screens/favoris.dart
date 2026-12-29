import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/preferences_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'navigation_principale.dart';

class FavorisScreen extends StatelessWidget {
  const FavorisScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar:
            barreTitre(context, 'Mes favoris', actions: const [BoutonPanier()]),
        body: ListenableBuilder(
          listenable: Listenable.merge(
              [PreferencesManager.instance, CatalogueManager.instance]),
          builder: (context, _) {
            final l = CatalogueManager.instance.produits
                .where((p) => PreferencesManager.instance.estFavori(p.id))
                .toList();
            if (l.isEmpty) {
              return EtatVide(
                icone: AppIcone.coeur,
                titre: 'Aucun favori',
                texte: 'Touchez le cœur d\'un produit pour le retrouver ici.',
                action: 'Parcourir les produits',
                onAction: () => NavigationPrincipale.aller(context, 1),
              );
            }
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 28),
              gridDelegate: grilleProduits(context),
              itemCount: l.length,
              itemBuilder: (context, i) =>
                  CarteProduit(l[i], key: ValueKey(l[i].id), origine: 'favori'),
            );
          },
        ),
      );
}
