import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/panier_manager.dart';
import '../models/produit.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';
import 'navigation_principale.dart';
import 'validation.dart';

class PanierScreen extends StatelessWidget {
  const PanierScreen({super.key});

  Future<void> _vider(BuildContext context) async {
    final ok = await confirmer(context,
        titre: 'Vider le panier ?',
        texte: 'Tous les articles seront retirés.',
        action: 'Vider');
    if (ok) PanierManager.instance.vider();
  }

  void _supprimer(BuildContext context, LignePanier l) {
    PanierManager.instance.definir(l.format.id, 0);
    afficherMessage(context, '${l.produit.nom} retiré du panier',
        icone: AppIcone.corbeille,
        action: 'Annuler',
        onAction: () =>
            PanierManager.instance.definir(l.format.id, l.quantite));
  }

  @override
  Widget build(BuildContext context) {
    final panier = PanierManager.instance, cat = CatalogueManager.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([panier, cat]),
      builder: (context, _) {
        final lignes = panier.lignes;
        final dedans = {for (final l in lignes) l.produit.id};
        final complements = cat.produits
            .where((p) =>
                p.disponible &&
                p.categorie == 'snack' &&
                !dedans.contains(p.id))
            .toList();
        return Scaffold(
          appBar: barreTitre(context, 'Panier', actions: [
            if (lignes.isNotEmpty)
              TextButton(
                  onPressed: () => _vider(context), child: const Text('Vider'))
          ]),
          body: lignes.isEmpty
              ? EtatVide(
                  icone: AppIcone.sac,
                  titre: 'Votre panier est vide',
                  texte:
                      'Un espresso, un latte glacé ? Choisissez vos boissons, nous nous occupons du reste.',
                  action: 'Découvrir les produits',
                  onAction: () => NavigationPrincipale.aller(context, 1),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                        children: [
                          for (final l in lignes)
                            Padding(
                              key: ValueKey(l.format.id),
                              padding: const EdgeInsets.fromLTRB(
                                  Dim.marge, 0, Dim.marge, 12),
                              child: Dismissible(
                                key: ValueKey('glisser-${l.format.id}'),
                                direction: DismissDirection.endToStart,
                                onDismissed: (_) => _supprimer(context, l),
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 24),
                                  decoration: BoxDecoration(
                                      color: AppColors.rouge,
                                      borderRadius:
                                          BorderRadius.circular(Dim.rayon)),
                                  child: const Icone(AppIcone.corbeille,
                                      taille: 24),
                                ),
                                child: _LignePanier(l,
                                    onSupprimer: () => _supprimer(context, l)),
                              ),
                            ),
                          if (complements.isNotEmpty) ...[
                            const TitreSection('Pour accompagner',
                                padding:
                                    EdgeInsets.fromLTRB(Dim.marge, 16, 8, 10)),
                            for (final p in complements) _Complement(p),
                          ],
                          Padding(
                              padding: const EdgeInsets.fromLTRB(
                                  Dim.marge, 18, Dim.marge, 0),
                              child: const RecapMontants()),
                        ]),
                  ),
                ),
          bottomNavigationBar: lignes.isEmpty
              ? null
              : BarreBasse(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (!panier.commandable)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                            'Retirez les articles épuisés pour continuer.',
                            style: AppTextes.secondaire
                                .copyWith(color: AppColors.attente)),
                      ),
                    BoutonPrincipal(
                      'Commander',
                      suffixe: fcfa(panier.totalPrix),
                      onPressed: panier.commandable
                          ? () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => const ValidationScreen()))
                          : null,
                    ),
                  ]),
                ),
        );
      },
    );
  }
}

/// Sous-total, remises, livraison et total : panier et validation.
class RecapMontants extends StatelessWidget {
  const RecapMontants({super.key});

  @override
  Widget build(BuildContext context) {
    final p = PanierManager.instance;
    return Carte(
      child: Column(children: [
        LigneMontant('Sous-total (${pluriel(p.totalArticles, 'article')})',
            fcfa(p.sousTotal + p.economies)),
        if (p.economies > 0)
          LigneMontant('Remises', fcfa(-p.economies),
              couleur: AppColors.succes),
        LigneMontant('Livraison',
            p.fraisLivraison == 0 ? 'Gratuite' : fcfa(p.fraisLivraison),
            couleur:
                p.fraisLivraison == 0 ? AppColors.succes : AppColors.blanc),
        const Divider(height: 20, color: AppColors.bordure),
        LigneMontant('Total', fcfa(p.totalPrix), fort: true),
      ]),
    );
  }
}

class _LignePanier extends StatelessWidget {
  final LignePanier l;
  final VoidCallback onSupprimer;
  const _LignePanier(this.l, {required this.onSupprimer});

  @override
  Widget build(BuildContext context) {
    return Carte(
      padding: const EdgeInsets.all(10),
      onTap: () => ouvrirProduit(context, l.produit),
      child: Row(children: [
        SizedBox(
            width: 76,
            height: 88,
            child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Vitrine(
                    visuel: l.produit.visuel,
                    image: l.produit.image,
                    marge: const EdgeInsets.all(5)))),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.produit.nom,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextes.sousTitre),
            const SizedBox(height: 2),
            Text('${l.format.nom} · ${l.format.volume}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextes.legende),
            const SizedBox(height: 8),
            if (!l.disponible)
              Row(children: [
                const Etiquette('Épuisé',
                    couleur: AppColors.attente, fond: AppColors.attenteFond),
                const Spacer(),
                TextButton(
                    onPressed: onSupprimer, child: const Text('Retirer')),
              ])
            else
              Row(children: [
                Expanded(child: Prix(l.total, avant: l.totalSansRemise)),
                const SizedBox(width: 8),
                SelecteurQuantite(
                    quantite: l.quantite,
                    min: 0,
                    onChange: (q) => q == 0
                        ? onSupprimer()
                        : PanierManager.instance.definir(l.format.id, q)),
              ]),
          ]),
        ),
      ]),
    );
  }
}

class _Complement extends StatelessWidget {
  final Produit p;
  const _Complement(this.p);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge, 10),
        child: Pressable(
          onTap: () => ouvrirProduit(context, p),
          child: Row(children: [
            SizedBox(
                width: 56,
                height: 56,
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Vitrine(
                        visuel: p.visuel,
                        image: p.image,
                        marge: const EdgeInsets.all(3)))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.nom, style: AppTextes.sousTitre),
                    const SizedBox(height: 2),
                    Text(
                        fcfa(CatalogueManager.instance
                            .prixDe(p, p.formatParDefaut)),
                        style: AppTextes.secondaire),
                  ]),
            ),
            BoutonAjout(p),
          ]),
        ),
      );
}
