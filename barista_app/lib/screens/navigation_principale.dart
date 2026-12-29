import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/commandes_manager.dart';
import '../managers/panier_manager.dart';
import '../managers/preferences_manager.dart';
import '../managers/utilisateur_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/carte_produit.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'accueil.dart';
import 'commandes.dart';
import 'produits.dart';
import 'profil.dart';
import 'suivi_commande.dart';

/// Coque de l'application : quatre onglets conservés en mémoire et le panier
/// au centre, toujours accessible.
class NavigationPrincipale extends StatefulWidget {
  const NavigationPrincipale({super.key});

  static final ValueNotifier<int> onglet = ValueNotifier(0);

  /// Revient à la coque et affiche l'onglet demandé.
  static void aller(BuildContext context, int index) {
    onglet.value = index;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// Ouvre le catalogue sur une sélection.
  static void catalogue(BuildContext context, FiltresProduits f) {
    ProduitsScreen.filtres.value = f;
    aller(context, 1);
  }

  @override
  State<NavigationPrincipale> createState() => _NavigationPrincipaleState();
}

class _NavigationPrincipaleState extends State<NavigationPrincipale>
    with WidgetsBindingObserver {
  final _visites = <int>{0};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NavigationPrincipale.onglet.value = 0;
    ProduitsScreen.filtres.value = const FiltresProduits();
    CommandesManager.instance.derniereAlerte.addListener(_annoncer);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      CatalogueManager.instance.charger();
      CommandesManager.instance.charger();
      UtilisateurManager.instance.chargerAdresses();
    });
  }

  @override
  void dispose() {
    CommandesManager.instance.derniereAlerte.removeListener(_annoncer);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      CommandesManager.instance.premierPlan(true);
    }
    if (s == AppLifecycleState.paused) {
      CommandesManager.instance.premierPlan(false);
    }
  }

  /// Annonce un changement d'étape, sauf si le client regarde déjà la commande.
  void _annoncer() {
    final a = CommandesManager.instance.derniereAlerte.value;
    if (a == null ||
        !mounted ||
        !PreferencesManager.instance.alertesSuivi ||
        SuiviCommandeScreen.affichee == a.commande.reference) return;
    final (c, _, i) = EtiquetteStatut.style(a.statut);
    afficherMessage(context, a.statut.detail,
        icone: i,
        couleur: c,
        action: 'Suivre',
        onAction: () => ouvrirSuivi(context, a.commande.reference));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: NavigationPrincipale.onglet,
      builder: (context, onglet, _) {
        _visites.add(onglet);
        Widget page(int i, Widget w) => _visites.contains(i)
            ? TickerMode(enabled: i == onglet, child: w)
            : const SizedBox.shrink();
        return PopScope(
          canPop: onglet == 0,
          onPopInvokedWithResult: (sorti, _) {
            if (!sorti) NavigationPrincipale.onglet.value = 0;
          },
          child: Scaffold(
            body: IndexedStack(index: onglet, children: [
              page(0, const AccueilScreen()),
              page(1, const ProduitsScreen()),
              page(2, const CommandesScreen()),
              page(3, const ProfilScreen()),
            ]),
            bottomNavigationBar: _Barre(onglet: onglet),
          ),
        );
      },
    );
  }
}

class _Barre extends StatelessWidget {
  final int onglet;
  const _Barre({required this.onglet});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
          color: Color(0xFF0C0C0C),
          border: Border(top: BorderSide(color: Color(0xFF1F1F1F)))),
      child: SafeArea(
        top: false,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SizedBox(
            height: 68,
            child: Row(children: [
              _item(0, AppIcone.accueil, AppIcone.accueilPlein, 'Accueil'),
              _item(1, AppIcone.boisson, AppIcone.boissonPlein, 'Produits'),
              const Expanded(child: _BoutonCentral()),
              ListenableBuilder(
                listenable: CommandesManager.instance,
                builder: (context, _) => _item(
                    2, AppIcone.commande, AppIcone.commandePlein, 'Commandes',
                    point: CommandesManager.instance.actives.isNotEmpty),
              ),
              _item(3, AppIcone.profil, AppIcone.profilPlein, 'Profil'),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, AppIcone ligne, AppIcone plein, String label,
      {bool point = false}) {
    final actif = i == onglet;
    final couleur = actif ? AppColors.rougeVif : AppColors.grisTexte;
    return Expanded(
      child: Semantics(
        button: true,
        selected: actif,
        label: point ? '$label, commande en cours' : label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: () => NavigationPrincipale.onglet.value = i,
          radius: 40,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(clipBehavior: Clip.none, children: [
              AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icone(actif ? plein : ligne,
                      key: ValueKey(actif), taille: 24, couleur: couleur)),
              if (point)
                Positioned(
                  right: -3,
                  top: -2,
                  child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                          color: AppColors.info,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0xFF0C0C0C), width: 1.5))),
                ),
            ]),
            const SizedBox(height: 5),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 10.5,
                        height: 1.2,
                        fontWeight: actif ? FontWeight.w700 : FontWeight.w400,
                        color: couleur))),
          ]),
        ),
      ),
    );
  }
}

class _BoutonCentral extends StatelessWidget {
  const _BoutonCentral();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PanierManager.instance,
        builder: (context, _) {
          final n = PanierManager.instance.totalArticles;
          return Center(
            child: CiblePanier(
              child: Rebond(
                valeur: n,
                child: Semantics(
                  button: true,
                  label: 'Panier, ${pluriel(n, 'article')}',
                  excludeSemantics: true,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Material(
                      color: AppColors.rouge,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                          onTap: () => ouvrirPanier(context),
                          child: const SizedBox(
                              width: 54,
                              height: 54,
                              child: Center(
                                  child: Icone(AppIcone.sac, taille: 25)))),
                    ),
                    if (n > 0)
                      Positioned(
                          right: -4,
                          top: -3,
                          child: Pastille(n, inverse: true)),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

void ouvrirSuivi(BuildContext context, String reference) =>
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SuiviCommandeScreen(reference: reference)));
