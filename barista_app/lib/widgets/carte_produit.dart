import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/panier_manager.dart';
import '../managers/preferences_manager.dart';
import '../models/produit.dart';
import '../screens/detail_produit.dart';
import '../screens/panier.dart';
import '../theme/app_theme.dart';
import 'animations.dart';
import 'communs.dart';
import 'icone.dart';
import 'visuel_produit.dart';

void ouvrirProduit(BuildContext context, Produit p, {String origine = ''}) =>
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DetailProduitScreen(produit: p, origine: origine)));

void ouvrirPanier(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const PanierScreen()));

/// Badges d'un produit, du plus important au moins important.
List<Widget> badgesProduit(Produit p, {int max = 2}) {
  final cat = CatalogueManager.instance;
  final remise = cat.remiseDe(p);
  return [
    if (!p.disponible) const Etiquette('Épuisé', fond: Color(0xFF3A3A3A)),
    if (remise > 0) Etiquette('-$remise %', icone: AppIcone.etiquette),
    if (p.nouveau)
      const Etiquette('Nouveau',
          icone: AppIcone.etincelle,
          couleur: Color(0xFF241408),
          fond: AppColors.creme),
    if (cat.estMeilleureVente(p))
      const Etiquette('Top vente',
          icone: AppIcone.flamme,
          couleur: AppColors.attente,
          fond: Color(0xE6251708)),
    if (p.estPack)
      const Etiquette('Pack',
          icone: AppIcone.pack,
          couleur: AppColors.creme,
          fond: Color(0xE62B2520)),
  ].take(max).toList();
}

/// Ajoute le format par défaut, ou ouvre la fiche si le choix compte.
class BoutonAjout extends StatelessWidget {
  final Produit produit;
  final FormatProduit? format;
  final double taille;
  const BoutonAjout(this.produit, {super.key, this.format, this.taille = 44});

  @override
  Widget build(BuildContext context) {
    final f = format ?? produit.formatParDefaut;
    final possible = produit.formatDisponible(f);
    return ListenableBuilder(
      listenable: PanierManager.instance,
      builder: (context, _) {
        final q = PanierManager.instance.quantiteDe(f.id);
        return Rebond(
          valeur: q,
          child: Semantics(
            button: true,
            enabled: possible,
            label:
                'Ajouter ${produit.nom}, ${f.nom}, au panier${q > 0 ? ', $q déjà ajoutés' : ''}',
            excludeSemantics: true,
            child: Stack(clipBehavior: Clip.none, children: [
              Material(
                color: possible ? AppColors.rouge : AppColors.surfaceHaute,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: Builder(
                  builder: (context) => InkWell(
                    onTap: !possible
                        ? null
                        : () {
                            volerVersPanier(context,
                                visuel: produit.visuel, image: produit.image);
                            PanierManager.instance.ajouter(f);
                          },
                    child: SizedBox(
                        width: taille,
                        height: taille,
                        child: Center(
                            child: Icone(AppIcone.plus,
                                taille: 21,
                                couleur: possible
                                    ? AppColors.blanc
                                    : AppColors.grisTexte))),
                  ),
                ),
              ),
              if (q > 0)
                Positioned(
                    right: -5, top: -6, child: Pastille(q, inverse: true)),
            ]),
          ),
        );
      },
    );
  }
}

class BoutonFavori extends StatelessWidget {
  final Produit produit;
  final double taille;
  const BoutonFavori(this.produit, {super.key, this.taille = 34});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PreferencesManager.instance,
        builder: (context, _) {
          final actif = PreferencesManager.instance.estFavori(produit.id);
          return Semantics(
            button: true,
            toggled: actif,
            label: actif
                ? 'Retirer ${produit.nom} des favoris'
                : 'Ajouter ${produit.nom} aux favoris',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  PreferencesManager.instance.basculerFavori(produit.id),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Container(
                    width: taille,
                    height: taille,
                    decoration: BoxDecoration(
                        color: const Color(0x99000000),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0x26FFFFFF))),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (child, a) => ScaleTransition(
                            scale: CurvedAnimation(
                                parent: a, curve: Curves.easeOutBack),
                            child: child),
                        child: Icone(
                            actif ? AppIcone.coeurPlein : AppIcone.coeur,
                            key: ValueKey(actif),
                            taille: taille * .54,
                            couleur:
                                actif ? AppColors.rougeVif : AppColors.blanc),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// Carte produit verticale : grilles et rayons horizontaux.
class CarteProduit extends StatelessWidget {
  final Produit produit;

  /// Distingue les animations de héros quand un produit apparaît deux fois.
  final String origine;

  /// Format mis en avant (rayon des lots).
  final FormatProduit? format;
  const CarteProduit(this.produit,
      {super.key, required this.origine, this.format});

  /// Hauteur nécessaire selon la taille de texte choisie par l'utilisateur.
  static double hauteur(BuildContext context) =>
      168 +
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6).scale(118);

  @override
  Widget build(BuildContext context) {
    final f = format ?? produit.formatParDefaut;
    final prix = CatalogueManager.instance.prixDe(produit, f);
    final plusieurs = format == null && produit.formats.length > 1;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Pressable(
        onTap: () => ouvrirProduit(context, produit, origine: origine),
        child: Container(
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(Dim.rayon),
              border: Border.all(color: AppColors.bordure)),
          clipBehavior: Clip.antiAlias,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                Hero(
                  tag: 'produit-$origine-${produit.id}',
                  child: AnimatedOpacity(
                    opacity: produit.disponible ? 1 : .45,
                    duration: const Duration(milliseconds: 200),
                    child: Vitrine(
                        visuel: produit.visuel,
                        image: produit.image,
                        marge: const EdgeInsets.fromLTRB(8, 14, 8, 6)),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  right: 44,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final b in badgesProduit(produit))
                          Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: b),
                      ]),
                ),
                Positioned(top: 2, right: 2, child: BoutonFavori(produit)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 11),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(produit.marque.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 10,
                            height: 1.2,
                            letterSpacing: .9,
                            color: AppColors.grisTexte)),
                    const SizedBox(height: 2),
                    Text(produit.nom,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextes.sousTitre.copyWith(height: 1.2)),
                    const SizedBox(height: 2),
                    Text(
                        plusieurs
                            ? '${f.volume} · ${produit.formats.length} formats'
                            : f.volume,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextes.legende),
                    const SizedBox(height: 4),
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (prix < f.prix)
                                Text(fcfa(f.prix),
                                    style: const TextStyle(
                                        fontSize: 11,
                                        height: 1.2,
                                        color: AppColors.grisTexte,
                                        decoration: TextDecoration.lineThrough,
                                        decorationColor: AppColors.grisTexte)),
                              FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(fcfa(prix),
                                      style: TextStyle(
                                          fontSize: 15,
                                          height: 1.2,
                                          fontWeight: FontWeight.w700,
                                          color: prix < f.prix
                                              ? AppColors.rougeVif
                                              : AppColors.blanc))),
                            ]),
                      ),
                      const SizedBox(width: 6),
                      BoutonAjout(produit, format: f, taille: 40),
                    ]),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Carte large : packs et lots, avec l'économie réalisée.
class CartePack extends StatelessWidget {
  final Produit produit;
  const CartePack(this.produit, {super.key});

  static double hauteur(BuildContext context) =>
      46 +
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6).scale(108);

  /// Le format à mettre en avant : le pack lui-même ou le premier lot en stock.
  static FormatProduit formatLot(Produit p) => p.estPack
      ? p.formatParDefaut
      : p.formats.firstWhere((f) => f.estLot && p.formatDisponible(f),
          orElse: () => p.formatParDefaut);

  @override
  Widget build(BuildContext context) {
    final f = formatLot(produit);
    final prix = CatalogueManager.instance.prixDe(produit, f);
    final gain = CatalogueManager.instance.economie(produit, f);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Pressable(
        onTap: () => ouvrirProduit(context, produit, origine: 'pack'),
        child: Container(
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(Dim.rayon),
              border: Border.all(color: AppColors.bordure)),
          clipBehavior: Clip.antiAlias,
          child: Row(children: [
            SizedBox(
                width: 118,
                height: double.infinity,
                child: Hero(
                    tag: 'produit-pack-${produit.id}',
                    child: Vitrine(
                        visuel: produit.visuel,
                        image: produit.image,
                        marge: const EdgeInsets.all(6)))),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(produit.nom,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextes.sousTitre),
                      const SizedBox(height: 3),
                      Text(
                        produit.estPack
                            ? produit.contenu
                                .map(
                                    (a) => '${a.quantite}\u00A0×\u00A0${a.nom}')
                                .join(' + ')
                            : '${f.nom} · ${f.volume}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextes.legende,
                      ),
                      const Spacer(),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (gain > 0)
                                      FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                              'Économisez ${fcfa(gain)}',
                                              style: AppTextes.legende.copyWith(
                                                  color: AppColors.succes))),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(fcfa(prix),
                                            style: AppTextes.sousTitre
                                                .copyWith(fontSize: 17))),
                                  ]),
                            ),
                            BoutonAjout(produit, format: f),
                          ]),
                    ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Rayon horizontal de cartes produit.
class RayonProduits extends StatelessWidget {
  final List<Produit> produits;
  final String origine;
  const RayonProduits(this.produits, {super.key, required this.origine});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: CarteProduit.hauteur(context),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
          itemCount: produits.length,
          separatorBuilder: (context, i) => const SizedBox(width: 12),
          itemBuilder: (context, i) => SizedBox(
              width: 164,
              child: Apparition(
                  rang: i, child: CarteProduit(produits[i], origine: origine))),
        ),
      );
}

/// Grille adaptée à la largeur : 2 colonnes sur téléphone, plus sur tablette.
SliverGridDelegate grilleProduits(BuildContext context) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 220,
      mainAxisExtent: CarteProduit.hauteur(context),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
    );

/// Icône panier des écrans secondaires, cible des ajouts.
class BoutonPanier extends StatelessWidget {
  const BoutonPanier({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PanierManager.instance,
        builder: (context, _) {
          final n = PanierManager.instance.totalArticles;
          return CiblePanier(
              child: Rebond(
                  valeur: n,
                  child: BoutonIcone(AppIcone.sac,
                      label: 'Panier',
                      pastille: n,
                      onPressed: () => ouvrirPanier(context))));
        },
      );
}
