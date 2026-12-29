import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../managers/livraisons_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'compte.dart';
import 'detail_livraison.dart';
import 'historique.dart';
import 'livraisons.dart';

/// Coque de l'application : trois onglets conservés en mémoire.
class NavigationPrincipale extends StatefulWidget {
  const NavigationPrincipale({super.key});

  @override
  State<NavigationPrincipale> createState() => _NavigationPrincipaleState();
}

class _NavigationPrincipaleState extends State<NavigationPrincipale>
    with WidgetsBindingObserver {
  final _m = LivraisonsManager.instance;
  final _visites = <int>{0};
  int _onglet = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _m.arrivee.addListener(_annoncerArrivee);
    _m.retiree.addListener(_annoncerRetrait);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _m.charger();
      _m.chargerBilan();
    });
  }

  @override
  void dispose() {
    _m.arrivee.removeListener(_annoncerArrivee);
    _m.retiree.removeListener(_annoncerRetrait);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _m.premierPlan(true);
    if (s == AppLifecycleState.paused) _m.premierPlan(false);
  }

  /// Sonnerie de notification du téléphone ; vibration dans tous les cas.
  Future<void> _sonner() async {
    HapticFeedback.vibrate();
    try {
      await const MethodChannel('barista_livreur/alerte')
          .invokeMethod('sonner');
    } on MissingPluginException {
      SystemSound.play(SystemSoundType.alert);
    } on PlatformException {
      // Pas de sonnerie disponible : le message à l'écran suffit.
    }
  }

  void _annoncerArrivee() {
    final c = _m.arrivee.value;
    if (c == null || !mounted) return;
    _sonner();
    afficherMessage(context, 'Nouvelle livraison : ${c.adresse.quartier}',
        icone: AppIcone.cloche,
        couleur: AppColors.creme,
        action: 'Voir',
        onAction: () => ouvrirLivraison(context, c));
  }

  void _annoncerRetrait() {
    final c = _m.retiree.value;
    if (c == null || !mounted) return;
    _sonner();
    afficherMessage(context,
        '${c.reference} n\'est plus à livrer : annulée ou confiée à un autre livreur.',
        icone: AppIcone.alerte, couleur: AppColors.attente);
  }

  void _aller(int i) {
    if (i != 0) _m.chargerBilan();
    setState(() => _onglet = i);
  }

  @override
  Widget build(BuildContext context) {
    _visites.add(_onglet);
    Widget page(int i, Widget w) => _visites.contains(i)
        ? TickerMode(enabled: i == _onglet, child: w)
        : const SizedBox.shrink();
    return PopScope(
      canPop: _onglet == 0,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _aller(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _onglet, children: [
          page(0, const LivraisonsScreen()),
          page(1, const HistoriqueScreen()),
          page(2, const CompteScreen()),
        ]),
        bottomNavigationBar: DecoratedBox(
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
                  ListenableBuilder(
                      listenable: _m,
                      builder: (context, _) => _item(
                          0, AppIcone.livraison, AppIcone.livraison, 'À livrer',
                          nombre: _m.enCours.length)),
                  _item(1, AppIcone.horloge, AppIcone.horloge, 'Historique'),
                  _item(2, AppIcone.profil, AppIcone.profilPlein, 'Compte'),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, AppIcone ligne, AppIcone plein, String label,
      {int nombre = 0}) {
    final actif = i == _onglet;
    final couleur = actif ? AppColors.rougeVif : AppColors.grisTexte;
    return Expanded(
      child: Semantics(
        button: true,
        selected: actif,
        label: nombre > 0 ? '$label, $nombre en cours' : label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: () => _aller(i),
          radius: 40,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(clipBehavior: Clip.none, children: [
              Icone(actif ? plein : ligne, taille: 24, couleur: couleur),
              if (nombre > 0)
                Positioned(right: -10, top: -7, child: Pastille(nombre)),
            ]),
            const SizedBox(height: 5),
            Text(label,
                maxLines: 1,
                style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: actif ? FontWeight.w700 : FontWeight.w400,
                    color: couleur)),
          ]),
        ),
      ),
    );
  }
}
