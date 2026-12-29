import 'package:flutter/material.dart';

import '../managers/commandes_manager.dart';
import '../models/commande.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'navigation_principale.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _m = CommandesManager.instance;

  /// Non lues à l'ouverture : restent signalées pendant la consultation.
  late final Set<String> _nouvelles = {
    for (final a in _m.alertes)
      if (_m.estNonLue(a)) _cle(a)
  };

  String _cle(AlerteCommande a) => '${a.commande.reference}-${a.statut.code}';

  @override
  void initState() {
    super.initState();
    _nouvelles; // calcul avant de marquer comme lues
    WidgetsBinding.instance.addPostFrameCallback((_) => _m.marquerLues());
  }

  String _titre(AlerteCommande a) => switch (a.statut) {
        StatutCommande.confirmee => 'Commande confirmée',
        StatutCommande.enPreparation => 'Commande en préparation',
        StatutCommande.enLivraison => 'Votre livreur est en route',
        StatutCommande.livree => 'Commande livrée',
        StatutCommande.annulee => 'Commande annulée',
      };

  String _texte(AlerteCommande a) => switch (a.statut) {
        StatutCommande.confirmee =>
          'Votre code de remise est disponible dans le suivi.',
        StatutCommande.enPreparation =>
          'Nous préparons ${pluriel(a.commande.nombreArticles, 'article')}.',
        StatutCommande.enLivraison =>
          a.commande.statut == StatutCommande.enLivraison
              ? 'Préparez votre code de remise.'
              : 'Départ de la boutique.',
        _ => a.statut.detail,
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreTitre(context, 'Notifications'),
        body: ListenableBuilder(
          listenable: _m,
          builder: (context, _) {
            final l = _m.alertes;
            if (l.isEmpty) {
              return const EtatVide(
                  icone: AppIcone.cloche,
                  titre: 'Rien de nouveau',
                  texte: 'Chaque étape de vos commandes sera annoncée ici.');
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 24),
              itemCount: l.length,
              itemBuilder: (context, i) {
                final a = l[i];
                final (c, f, icone) = EtiquetteStatut.style(a.statut);
                final nouvelle = _nouvelles.contains(_cle(a));
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Carte(
                    padding: const EdgeInsets.all(14),
                    onTap: () => ouvrirSuivi(context, a.commande.reference),
                    child: Row(children: [
                      PastilleIcone(icone, couleur: c, fond: f),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_titre(a), style: AppTextes.sousTitre),
                              const SizedBox(height: 2),
                              Text(_texte(a), style: AppTextes.secondaire),
                              const SizedBox(height: 4),
                              Text(
                                  '${a.commande.reference} · ${dateCourte(a.date)}, ${heure(a.date)}',
                                  style: AppTextes.legende),
                            ]),
                      ),
                      if (nouvelle)
                        Semantics(
                            label: 'Non lue',
                            child: Container(
                                width: 9,
                                height: 9,
                                margin: const EdgeInsets.only(left: 8),
                                decoration: const BoxDecoration(
                                    color: AppColors.rougeVif,
                                    shape: BoxShape.circle))),
                    ]),
                  ),
                );
              },
            );
          },
        ),
      );
}
