import 'dart:async';

import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/commandes_manager.dart';
import '../managers/preferences_manager.dart';
import '../managers/utilisateur_manager.dart';
import '../models/commande.dart';
import '../models/produit.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/carte_banniere.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';
import 'navigation_principale.dart';
import 'notifications.dart';
import 'produits.dart';
import 'recherche.dart';

class AccueilScreen extends StatelessWidget {
  const AccueilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cat = CatalogueManager.instance;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge(
            [cat, CommandesManager.instance, UtilisateurManager.instance]),
        builder: (context, _) {
          if (cat.catalogue == null && cat.erreur != null) {
            return EtatErreur(erreur: cat.erreur!, onReessayer: cat.charger);
          }
          return RefreshIndicator(
            color: AppColors.blanc,
            backgroundColor: AppColors.rouge,
            onRefresh: () => Future.wait(
                [cat.charger(), CommandesManager.instance.charger()]),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                const SliverToBoxAdapter(child: _Entete()),
                const SliverToBoxAdapter(child: _BarreRecherche()),
                if (cat.catalogue == null)
                  const SliverToBoxAdapter(child: _Attente())
                else
                  ..._contenu(context, cat),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _contenu(BuildContext context, CatalogueManager cat) {
    final actives = CommandesManager.instance.actives;
    final top = cat.meilleuresVentes;
    // Déjà visibles au-dessus : les meilleures ventes passent après les autres offres.
    final offres = [
      ...cat.offres.where((p) => !top.take(4).contains(p)),
      ...cat.offres.where(top.take(4).contains)
    ];
    final nouveautes = cat.nouveautes, packs = cat.packs;
    final aimees = <String>{};
    for (final id in PreferencesManager.instance.favoris) {
      final p = cat.trouver(id);
      if (p != null) aimees.add(p.categorie);
    }
    for (final c in CommandesManager.instance.commandes) {
      for (final l in c.lignes) {
        final t = cat.trouverFormat(l.formatId);
        if (t != null) aimees.add(t.$1.categorie);
      }
    }
    final pourVous = cat
        .recommandations(
            aimees, {...top.map((p) => p.id), ...nouveautes.map((p) => p.id)})
        .take(4)
        .toList();
    return [
      if (actives.isNotEmpty)
        SliverToBoxAdapter(child: _CommandeEnCours(actives.first)),
      const SliverToBoxAdapter(child: _Bannieres()),
      SliverToBoxAdapter(child: _Categories(cat)),
      if (top.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: TitreSection('Les plus commandés',
              action: 'Tout voir',
              onAction: () => NavigationPrincipale.catalogue(
                  context, const FiltresProduits())),
        ),
        SliverToBoxAdapter(child: RayonProduits(top, origine: 'top')),
      ],
      if (offres.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: TitreSection(
            cat.happyHourActif ? 'Happy Hour en cours' : 'Offres du moment',
            sousTitre: cat.happyHourActif
                ? '-${cat.catalogue!.happyHour.remise} % jusqu\'à ${cat.catalogue!.happyHour.fin} h'
                : 'Des prix réduits, dans la limite des stocks',
            action: 'Tout voir',
            onAction: () => NavigationPrincipale.catalogue(
                context, const FiltresProduits(offresSeules: true)),
          ),
        ),
        SliverToBoxAdapter(child: RayonProduits(offres, origine: 'offre')),
      ],
      const SliverToBoxAdapter(child: _Livraison()),
      if (nouveautes.isNotEmpty) ...[
        const SliverToBoxAdapter(
            child: TitreSection('Nouveautés',
                sousTitre: 'À découvrir en premier')),
        SliverToBoxAdapter(
            child: RayonProduits(nouveautes, origine: 'nouveau')),
      ],
      if (packs.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: TitreSection('Packs et lots',
              sousTitre: 'Plus on partage, plus on économise',
              action: 'Tout voir',
              onAction: () => NavigationPrincipale.catalogue(
                  context, const FiltresProduits(tailles: {TailleFormat.lot}))),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: CartePack.hauteur(context),
            child: LayoutBuilder(
              builder: (context, c) => ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
                itemCount: packs.length,
                separatorBuilder: (context, i) => const SizedBox(width: 12),
                itemBuilder: (context, i) => SizedBox(
                    width: (c.maxWidth - 72).clamp(260, 340),
                    child: CartePack(packs[i])),
              ),
            ),
          ),
        ),
      ],
      if (pourVous.isNotEmpty) ...[
        const SliverToBoxAdapter(child: TitreSection('Recommandé pour vous')),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
          sliver: SliverGrid.builder(
            gridDelegate: grilleProduits(context),
            itemCount: pourVous.length,
            itemBuilder: (context, i) =>
                CarteProduit(pourVous[i], origine: 'reco'),
          ),
        ),
      ],
    ];
  }
}

class _Entete extends StatelessWidget {
  const _Entete();

  @override
  Widget build(BuildContext context) {
    final u = UtilisateurManager.instance.utilisateur;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Image.asset('assets/images/logo_barista.png',
              height: 48, semanticLabel: 'BARISTA'),
          const Spacer(),
          BoutonIcone(
            AppIcone.cloche,
            label: 'Notifications',
            pastille: CommandesManager.instance.nonLues,
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
          const SizedBox(width: 10),
          Pressable(
              label: 'Mon profil',
              onTap: () => NavigationPrincipale.onglet.value = 3,
              child: Avatar(u.initiales, taille: 44)),
        ]),
        const SizedBox(height: 18),
        Text(u.prenom.isEmpty ? 'Bonjour' : 'Bonjour ${u.prenom}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextes.secondaire),
        const SizedBox(height: 2),
        Semantics(
            header: true,
            child:
                const Text('Que voulez-vous boire ?', style: AppTextes.ecran)),
      ]),
    );
  }
}

/// Initiales du client : l'ancienne photo venait d'un service tiers et
/// montrait un inconnu.
class Avatar extends StatelessWidget {
  final String initiales;
  final double taille;
  const Avatar(this.initiales, {super.key, required this.taille});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: taille,
          height: taille,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: AppColors.rougeFond,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.rouge, width: 1.5)),
          child: initiales.isEmpty
              ? Icone(AppIcone.profil, taille: taille * .5)
              : Text(initiales,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                      fontSize: taille * .34,
                      fontWeight: FontWeight.w700,
                      color: AppColors.blanc)),
        ),
      );
}

class _BarreRecherche extends StatelessWidget {
  const _BarreRecherche();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge, 18),
        child: Pressable(
          label: 'Rechercher un produit',
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const RechercheScreen())),
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.bordure)),
              child: Row(children: [
                const Icone(AppIcone.recherche,
                    taille: 20, couleur: AppColors.grisTexte),
                const SizedBox(width: 12),
                Expanded(
                    child: Text('Rechercher une boisson, un format…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextes.corps
                            .copyWith(color: AppColors.grisTexte))),
              ]),
            ),
          ),
        ),
      );
}

class _CommandeEnCours extends StatelessWidget {
  final Commande commande;
  const _CommandeEnCours(this.commande);

  @override
  Widget build(BuildContext context) {
    final (c, f, i) = EtiquetteStatut.style(commande.statut);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge, 18),
      child: Carte(
        onTap: () => ouvrirSuivi(context, commande.reference),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          PastilleIcone(i, couleur: c, fond: f),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(commande.statut.detail, style: AppTextes.sousTitre),
              const SizedBox(height: 2),
              Text('Voir le suivi et le code de remise',
                  style: AppTextes.legende),
            ]),
          ),
          const Icone(AppIcone.chevronDroite,
              taille: 20, couleur: AppColors.grisTexte),
        ]),
      ),
    );
  }
}

class _Bannieres extends StatefulWidget {
  const _Bannieres();

  @override
  State<_Bannieres> createState() => _BannieresState();
}

class _BannieresState extends State<_Bannieres> {
  final _page = PageController(viewportFraction: .9);
  Timer? _defilement;
  int _courante = 0;
  int _nombre = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _programmer();
  }

  /// Défile toutes les 6 s ; un geste relance le compte, et le défilement
  /// s'arrête hors de l'onglet ou si les animations sont réduites.
  void _programmer() {
    _defilement?.cancel();
    if (animationsReduites(context) || !TickerMode.of(context)) return;
    _defilement = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_page.hasClients && _nombre > 1) {
        _page.animateToPage((_courante + 1) % _nombre,
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeInOutCubic);
      }
    });
  }

  @override
  void dispose() {
    _defilement?.cancel();
    _page.dispose();
    super.dispose();
  }

  /// Carte et action d'une bannière ; `null` si elle n'a plus lieu d'être
  /// (produit retiré, Happy Hour coupé).
  (CarteBanniere, VoidCallback)? _banniere(Banniere b) {
    final cat = CatalogueManager.instance;
    var surTitre = b.surTitre, badge = b.badge, bouton = b.bouton;
    final VoidCallback ouvrir;
    switch (b.lienType) {
      case 'produit':
        final p = cat.trouver(b.lienId);
        if (p == null) return null;
        if (badge.isEmpty) badge = fcfa(cat.prixDe(p, p.formatParDefaut));
        ouvrir = () => ouvrirProduit(context, p);
      case 'happy_hour':
        final h = cat.catalogue!.happyHour;
        if (h.remise == 0) return null;
        final actif = cat.happyHourActif;
        if (surTitre.isEmpty) {
          surTitre = actif
              ? 'C\'est maintenant, jusqu\'à ${h.fin} h'
              : 'Tous les jours, de ${h.debut} h à ${h.fin} h';
        }
        if (badge.isEmpty) badge = '-${h.remise} %';
        if (bouton.isEmpty) {
          bouton = actif ? 'En profiter' : 'Voir les boissons';
        }
        ouvrir = () => _catalogue(FiltresProduits(offresSeules: actif));
      case 'categorie':
        if (!cat.categories.any((c) => c.id == b.lienId)) return null;
        ouvrir = () => _catalogue(FiltresProduits(categorie: b.lienId));
      case 'offres':
        ouvrir = () => _catalogue(const FiltresProduits(offresSeules: true));
      default:
        ouvrir = () => _catalogue(const FiltresProduits());
    }
    return (
      CarteBanniere(
          image: imageBanniere(b.image),
          surTitre: surTitre,
          titre: b.titre,
          badge: badge,
          bouton: bouton.isEmpty ? 'Découvrir' : bouton),
      ouvrir
    );
  }

  void _catalogue(FiltresProduits f) =>
      NavigationPrincipale.catalogue(context, f);

  @override
  Widget build(BuildContext context) {
    final l = [
      for (final b in CatalogueManager.instance.catalogue!.bannieres)
        if (_banniere(b) case final x?) x
    ];
    _nombre = l.length;
    if (l.isEmpty) return const SizedBox.shrink();
    // Une bannière a pu être retirée depuis l'administration.
    if (_courante >= l.length) _courante = l.length - 1;
    return Column(children: [
      SizedBox(
        height: hauteurBanniere(context),
        child: Listener(
          onPointerDown: (_) => _defilement?.cancel(),
          onPointerUp: (_) => _programmer(),
          onPointerCancel: (_) => _programmer(),
          child: PageView.builder(
            controller: _page,
            itemCount: l.length,
            onPageChanged: (i) => setState(() => _courante = i),
            itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Pressable(onTap: l[i].$2, child: l[i].$1)),
          ),
        ),
      ),
      const SizedBox(height: 12),
      ExcludeSemantics(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < l.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _courante ? 22 : 6,
              height: 6,
              decoration: BoxDecoration(
                  color: i == _courante
                      ? AppColors.rouge
                      : const Color(0xFF3A3A3A),
                  borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      ),
    ]);
  }
}

class _Categories extends StatelessWidget {
  final CatalogueManager cat;
  const _Categories(this.cat);

  static const _visuels = {
    'chaud': 'cappuccino',
    'froid': 'iced_latte',
    'snack': 'croissant',
    'pack': 'pack_matin'
  };

  /// Photo du premier produit de la catégorie qui en a une.
  String? _photo(String categorie) => cat.produits
      .where((p) =>
          p.categorie == categorie && VisuelProduit.estPhoto(p.image))
      .firstOrNull
      ?.image;

  @override
  Widget build(BuildContext context) {
    final l = cat.categories;
    // Jusqu'à quatre, elles se partagent la largeur ; au-delà, elles défilent.
    final defile = l.length > 4;
    // Le plus long mot (« Rafraîchissantes ») doit tenir sans être coupé.
    final largeur =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4).scale(128);
    final tuiles = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, c) in l.indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        if (defile)
          SizedBox(width: largeur, child: _tuile(context, c))
        else
          Expanded(child: _tuile(context, c)),
      ],
    ]);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: defile
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
                child: tuiles)
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
                child: tuiles),
      ),
    );
  }

  Widget _tuile(BuildContext context, Categorie c) => Pressable(
        onTap: () => NavigationPrincipale.catalogue(
            context, FiltresProduits(categorie: c.id)),
        child: Column(children: [
          AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(Dim.rayon),
                  child: Vitrine(
                      visuel: _visuels[c.id] ?? 'gobelet',
                      image: _photo(c.id),
                      marge: const EdgeInsets.all(5)))),
          const SizedBox(height: 8),
          Text(c.nom,
              maxLines: 3,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppTextes.corps.copyWith(
                  fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _Livraison extends StatelessWidget {
  const _Livraison();

  @override
  Widget build(BuildContext context) {
    final frais = CatalogueManager.instance.catalogue!.fraisLivraison;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Dim.marge, 28, Dim.marge, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Dim.rayon),
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3A1010), AppColors.surface]),
          border: Border.all(color: AppColors.rouge.withAlpha(90)),
        ),
        child: Row(children: [
          const PastilleIcone(AppIcone.livraison, taille: 48),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  frais == 0
                      ? 'Livraison gratuite'
                      : 'Livraison à ${fcfa(frais)}',
                  style: AppTextes.sousTitre),
              const SizedBox(height: 3),
              const Text('Chez vous en 20 min, remise sécurisée par code',
                  style: AppTextes.secondaire),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Attente extends StatelessWidget {
  const _Attente();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Chargement du catalogue',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Squelette(hauteur: 200, largeur: double.infinity, rayon: 24),
            const SizedBox(height: 36),
            Row(children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                const Expanded(
                    child: AspectRatio(aspectRatio: 1, child: Squelette()))
              ],
            ]),
            const SizedBox(height: 36),
            const Squelette(hauteur: 20, largeur: 180, rayon: 8),
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < 2; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                const Expanded(child: Squelette(hauteur: 240))
              ],
            ]),
          ]),
        ),
      );
}
