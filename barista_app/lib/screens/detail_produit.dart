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

class DetailProduitScreen extends StatefulWidget {
  final Produit produit;

  /// Rayon d'où vient le client, pour l'animation du visuel.
  final String origine;
  const DetailProduitScreen(
      {super.key, required this.produit, this.origine = ''});

  @override
  State<DetailProduitScreen> createState() => _DetailProduitScreenState();
}

class _DetailProduitScreenState extends State<DetailProduitScreen> {
  final _visuel = GlobalKey();
  late String _formatId = (widget.origine == 'pack'
          ? CartePack.formatLot(widget.produit)
          : widget.produit.formatParDefaut)
      .id;
  int _quantite = 1;
  bool _ajoute = false;

  void _ajouter(Produit p, FormatProduit f) {
    volerVersPanier(_visuel.currentContext ?? context,
        visuel: p.visuel, image: p.image);
    PanierManager.instance.ajouter(f, _quantite);
    setState(() {
      _ajoute = true;
      _quantite = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    return ListenableBuilder(
      listenable: cat,
      builder: (context, _) {
        // Le catalogue peut avoir été actualisé depuis l'ouverture.
        final p = cat.trouver(widget.produit.id) ?? widget.produit;
        final f = p.formats.firstWhere((x) => x.id == _formatId,
            orElse: () => p.formatParDefaut);
        final dispo = p.formatDisponible(f);
        final prix = cat.prixDe(p, f);
        final similaires = cat.similaires(p);
        final hauteur =
            (MediaQuery.sizeOf(context).height * .42).clamp(240.0, 420.0);
        return Scaffold(
          body: CustomScrollView(slivers: [
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              expandedHeight: hauteur,
              leadingWidth: 64,
              leading: Center(
                  child: BoutonIcone(AppIcone.retour,
                      label: 'Retour',
                      fond: const Color(0xCC141414),
                      onPressed: () => Navigator.maybePop(context))),
              actions: [
                BoutonFavori(p, taille: 44),
                const SizedBox(width: 8),
                const BoutonPanier(),
                const SizedBox(width: Dim.marge)
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Hero(
                  tag: 'produit-${widget.origine}-${p.id}',
                  child: Vitrine(
                    key: _visuel,
                    visuel: p.visuel,
                    image: p.image,
                    marge: EdgeInsets.fromLTRB(
                        24, MediaQuery.paddingOf(context).top + 34, 24, 22),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Padding(
                    padding:
                        const EdgeInsets.fromLTRB(Dim.marge, 22, Dim.marge, 0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: badgesProduit(p, max: 4)),
                          const SizedBox(height: 12),
                          Text(p.marque.toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  height: 1.2,
                                  letterSpacing: 1.2,
                                  color: AppColors.grisTexte)),
                          const SizedBox(height: 4),
                          Semantics(
                              header: true,
                              child: Text(p.nom,
                                  style:
                                      AppTextes.ecran.copyWith(fontSize: 30))),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                                child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    layoutBuilder: (c, prec) => Stack(
                                        alignment: Alignment.centerLeft,
                                        children: [...prec, if (c != null) c]),
                                    child: Prix(prix,
                                        avant: f.prix,
                                        taille: 22,
                                        key: ValueKey(prix)))),
                            _Disponibilite(dispo),
                          ]),
                          const SizedBox(height: 24),
                          Text(
                              p.formats.length > 1
                                  ? 'Choisissez votre format'
                                  : 'Format',
                              style: AppTextes.sousTitre),
                          const SizedBox(height: 10),
                          for (final x in p.formats)
                            _ChoixFormat(
                              produit: p,
                              format: x,
                              actif: x.id == f.id,
                              onTap: () => setState(() {
                                _formatId = x.id;
                                _ajoute = false;
                              }),
                            ),
                          const SizedBox(height: 18),
                          const Text('Description', style: AppTextes.sousTitre),
                          const SizedBox(height: 8),
                          Text(p.description,
                              style: AppTextes.corps.copyWith(
                                  color: const Color(0xFFCFCFCF),
                                  height: 1.55)),
                          if (p.notes.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final n in p.notes)
                                Etiquette(n,
                                    couleur: AppColors.creme,
                                    fond: const Color(0xFF2B2520))
                            ]),
                          ],
                          if (p.estPack) ...[
                            const SizedBox(height: 26),
                            _Contenu(p, f)
                          ],
                          const SizedBox(height: 26),
                          Carte(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            child: Column(children: [
                              _garantie(
                                  AppIcone.livraison,
                                  'Livraison',
                                  cat.catalogue?.fraisLivraison == 0
                                      ? 'Gratuite, en 20 min'
                                      : fcfa(
                                          cat.catalogue?.fraisLivraison ?? 0)),
                              const Divider(
                                  height: 1, color: AppColors.bordure),
                              _garantie(AppIcone.bouclier, 'Remise sécurisée',
                                  'Avec un code connu de vous seul'),
                              const Divider(
                                  height: 1, color: AppColors.bordure),
                              _garantie(AppIcone.billet, 'Paiement',
                                  'À la réception'),
                            ]),
                          ),
                        ]),
                  ),
                ),
              ),
            ),
            if (similaires.isNotEmpty) ...[
              const SliverToBoxAdapter(
                  child: TitreSection('Vous aimerez aussi')),
              SliverToBoxAdapter(
                  child:
                      RayonProduits(similaires, origine: 'similaire-${p.id}')),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]),
          bottomNavigationBar: BarreBasse(
            child: _ajoute
                ? Row(children: [
                    Expanded(
                        child: BoutonSecondaire('Continuer',
                            onPressed: () => Navigator.maybePop(context))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: BoutonPrincipal('Voir le panier',
                            icone: AppIcone.coche,
                            onPressed: () => ouvrirPanier(context))),
                  ])
                : Row(children: [
                    if (dispo) ...[
                      SelecteurQuantite(
                          quantite: _quantite,
                          onChange: (q) => setState(() => _quantite = q)),
                      const SizedBox(width: 12)
                    ],
                    Expanded(
                        child: BoutonPrincipal(
                            dispo ? 'Ajouter' : 'Indisponible',
                            suffixe: dispo ? fcfa(prix * _quantite) : null,
                            onPressed: dispo ? () => _ajouter(p, f) : null)),
                  ]),
          ),
        );
      },
    );
  }

  Widget _garantie(AppIcone i, String titre, String detail) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Icone(i, taille: 20, couleur: AppColors.rougeVif),
          const SizedBox(width: 12),
          Text(titre,
              style: AppTextes.corps.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          Expanded(
              child: Text(detail,
                  textAlign: TextAlign.right, style: AppTextes.secondaire)),
        ]),
      );
}

class _Disponibilite extends StatelessWidget {
  final bool dispo;
  const _Disponibilite(this.dispo);

  @override
  Widget build(BuildContext context) {
    final c = dispo ? AppColors.succes : AppColors.attente;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 7),
      Text(dispo ? 'Disponible' : 'Épuisé',
          style: AppTextes.secondaire
              .copyWith(color: c, fontWeight: FontWeight.w700)),
    ]);
  }
}

class _ChoixFormat extends StatelessWidget {
  final Produit produit;
  final FormatProduit format;
  final bool actif;
  final VoidCallback onTap;
  const _ChoixFormat(
      {required this.produit,
      required this.format,
      required this.actif,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dispo = produit.formatDisponible(format);
    final prix = CatalogueManager.instance.prixDe(produit, format);
    final gain = CatalogueManager.instance.economie(produit, format);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: actif,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: actif ? AppColors.rougeFond : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: actif ? AppColors.rougeVif : AppColors.bordure,
                  width: 1.3),
            ),
            child: Row(children: [
              PointChoix(actif),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(
                            text: format.nom,
                            style: AppTextes.sousTitre.copyWith(
                                color: dispo
                                    ? AppColors.blanc
                                    : AppColors.grisTexte)),
                        TextSpan(
                            text: '  ${format.volume}',
                            style: AppTextes.secondaire),
                      ])),
                      if (!dispo)
                        Text('Épuisé pour le moment',
                            style: AppTextes.legende
                                .copyWith(color: AppColors.attente))
                      else if (gain > 0)
                        Text(
                          format.estLot
                              ? '${fcfa((prix / format.unites).round())} l\'unité · économisez ${fcfa(gain)}'
                              : 'Économisez ${fcfa(gain)}',
                          style: AppTextes.legende
                              .copyWith(color: AppColors.succes),
                        ),
                    ]),
              ),
              const SizedBox(width: 8),
              Text(fcfa(prix),
                  style: AppTextes.sousTitre.copyWith(
                      color: dispo ? AppColors.blanc : AppColors.grisTexte)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  final Produit p;
  final FormatProduit f;
  const _Contenu(this.p, this.f);

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    final valeur = cat.valeurSeparee(p, f), gain = cat.economie(p, f);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Dans ce pack', style: AppTextes.sousTitre),
      const SizedBox(height: 10),
      Carte(
        child: Column(children: [
          for (final a in p.contenu)
            LigneMontant('${a.quantite} × ${a.nom}',
                cat.prixArticle(a) == null ? '' : fcfa(cat.prixArticle(a)!),
                couleur: AppColors.grisTexte),
          if (gain > 0) ...[
            const Divider(height: 18, color: AppColors.bordure),
            LigneMontant('Achetés séparément', fcfa(valeur!),
                couleur: AppColors.grisTexte),
            LigneMontant('Votre économie', fcfa(gain),
                couleur: AppColors.succes),
          ],
        ]),
      ),
    ]);
  }
}
