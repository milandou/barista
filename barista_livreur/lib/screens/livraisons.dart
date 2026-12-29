import 'package:flutter/material.dart';

import '../managers/livraisons_manager.dart';
import '../models/commande.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_livraison.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import 'detail_livraison.dart';

/// Livraisons en cours, dans l'ordre où elles demandent une action.
class LivraisonsScreen extends StatelessWidget {
  const LivraisonsScreen({super.key});

  static const _groupes = [
    (StatutCommande.enLivraison, 'En route', null),
    (
      StatutCommande.enPreparation,
      'À récupérer',
      'Passez les prendre à la boutique'
    ),
    (StatutCommande.confirmee, 'À venir', 'La boutique va les préparer'),
  ];

  @override
  Widget build(BuildContext context) {
    final m = LivraisonsManager.instance;
    return SafeArea(
      bottom: false,
      child: Colonne(
        child: ListenableBuilder(
          listenable: m,
          builder: (context, _) =>
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const EnTete('À livrer'),
            if (m.charge && m.erreur != null) const BandeauHorsLigne(),
            Expanded(child: _contenu(context, m)),
          ]),
        ),
      ),
    );
  }

  Widget _contenu(BuildContext context, LivraisonsManager m) {
    if (!m.charge) {
      return m.erreur == null
          ? const ListeSquelette()
          : EtatErreur(erreur: m.erreur!, onReessayer: m.charger);
    }
    return RefreshIndicator(
      onRefresh: m.charger,
      color: AppColors.rougeVif,
      backgroundColor: AppColors.surfaceHaute,
      child: m.enCours.isEmpty
          ? const PleinEcran(
              child: EtatVide(
                  icone: AppIcone.livraison,
                  titre: 'Rien à livrer',
                  texte:
                      'Gardez l\'application ouverte : elle sonne dès que la boutique vous confie une commande.'))
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(Dim.marge, 0, Dim.marge, 24),
              children: [
                for (final (statut, titre, detail) in _groupes)
                  if (m.avec(statut) case final l when l.isNotEmpty) ...[
                    TitreSection(titre,
                        sousTitre: detail,
                        padding: const EdgeInsets.fromLTRB(0, 14, 0, 10)),
                    for (final c in l)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: CarteLivraison(
                            key: ValueKey(c.reference),
                            livraison: c,
                            onTap: () => ouvrirLivraison(context, c)),
                      ),
                  ],
              ],
            ),
    );
  }
}
