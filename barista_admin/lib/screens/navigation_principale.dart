import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/catalogue_manager.dart';
import '../managers/commandes_manager.dart';
import '../managers/livreurs_manager.dart';
import '../models/commande.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'commandes.dart';
import 'comptes.dart';
import 'detail_commande.dart';
import 'produits.dart';
import 'reglages.dart';
import 'tableau.dart';

/// Coque de l'application : cinq onglets conservés en mémoire.
class NavigationPrincipale extends StatefulWidget {
  const NavigationPrincipale({super.key});

  static final ValueNotifier<int> onglet = ValueNotifier(0);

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
    CommandesScreen.filtre.value = null;
    CommandesScreen.segment.value = 0;
    CommandesManager.instance.arrivee.addListener(_annoncer);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      CommandesManager.instance.charger();
      CatalogueManager.instance.charger();
      LivreursManager.instance.charger();
    });
  }

  @override
  void dispose() {
    CommandesManager.instance.arrivee.removeListener(_annoncer);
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

  /// Sonnerie de notification du téléphone ; vibration dans tous les cas.
  Future<void> _sonner() async {
    HapticFeedback.vibrate();
    try {
      await const MethodChannel('barista_admin/alerte').invokeMethod('sonner');
    } on MissingPluginException {
      SystemSound.play(SystemSoundType.alert);
    } on PlatformException {
      // Pas de sonnerie disponible : le message à l'écran suffit.
    }
  }

  void _annoncer() {
    final c = CommandesManager.instance.arrivee.value;
    if (c == null || !mounted) return;
    _sonner();
    afficherMessage(
        context, 'Nouvelle commande de ${c.client.nom} : ${fcfa(c.total)}',
        icone: AppIcone.cloche,
        couleur: AppColors.creme,
        action: 'Voir',
        onAction: () => ouvrirCommande(context, c));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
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
                page(0, const TableauScreen()),
                page(1, const CommandesScreen()),
                page(2, const ProduitsScreen()),
                page(3, const ComptesScreen()),
                page(4, const ReglagesScreen()),
              ]),
              bottomNavigationBar: _Barre(onglet: onglet),
            ),
          );
        },
      );
}

class _Barre extends StatelessWidget {
  final int onglet;
  const _Barre({required this.onglet});

  @override
  Widget build(BuildContext context) => DecoratedBox(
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
                ListenableBuilder(
                  listenable: CommandesManager.instance,
                  builder: (context, _) => _item(
                      1, AppIcone.commande, AppIcone.commandePlein, 'Commandes',
                      nombre: CommandesManager.instance
                          .nombre(StatutCommande.confirmee)),
                ),
                _item(2, AppIcone.boisson, AppIcone.boissonPlein, 'Produits'),
                _item(
                    3, AppIcone.personnes, AppIcone.personnesPlein, 'Comptes'),
                _item(4, AppIcone.reglages, AppIcone.reglages, 'Réglages'),
              ]),
            ),
          ),
        ),
      );

  Widget _item(int i, AppIcone ligne, AppIcone plein, String label,
      {int nombre = 0}) {
    final actif = i == onglet;
    final couleur = actif ? AppColors.rougeVif : AppColors.grisTexte;
    return Expanded(
      child: Semantics(
        button: true,
        selected: actif,
        label: nombre > 0 ? '$label, $nombre à traiter' : label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: () => NavigationPrincipale.onglet.value = i,
          radius: 40,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(clipBehavior: Clip.none, children: [
              Icone(actif ? plein : ligne, taille: 24, couleur: couleur),
              if (nombre > 0)
                Positioned(right: -10, top: -7, child: Pastille(nombre)),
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
