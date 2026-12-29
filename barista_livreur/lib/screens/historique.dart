import 'package:flutter/material.dart';

import '../managers/livraisons_manager.dart';
import '../models/commande.dart';
import '../services/livreur_api.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_livraison.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/liste_paginee.dart';
import 'detail_livraison.dart';

class HistoriqueScreen extends StatelessWidget {
  const HistoriqueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = LivraisonsManager.instance;
    return SafeArea(
      bottom: false,
      child: Colonne(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const EnTete('Historique'),
          Expanded(
            child: ListenableBuilder(
              listenable: m,
              builder: (context, _) => ListePaginee<Commande>(
                key: ValueKey(m.remises),
                charger: LivreurApi.instance.terminees,
                entete: m.bilan == null ? null : _Journee(m.bilan!),
                vide: const EtatVide(
                    icone: AppIcone.horloge,
                    titre: 'Aucune livraison terminée',
                    texte: 'Vos remises apparaîtront ici.'),
                element: (context, c, _) => CarteLivraison(
                    livraison: c, onTap: () => ouvrirLivraison(context, c)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Ce que le livreur doit rapporter à la boutique en fin de journée.
class _Journee extends StatelessWidget {
  final Bilan b;
  const _Journee(this.b);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Carte(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Aujourd\'hui', style: AppTextes.legende),
            const SizedBox(height: 2),
            Text(
                b.livreesJour == 0
                    ? 'Aucune remise'
                    : '${pluriel(b.livreesJour, 'livraison')} terminée${b.livreesJour > 1 ? 's' : ''}',
                style: AppTextes.titre),
            if (b.encaisseJour.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final e in b.encaisseJour.entries)
                LigneMontant('Encaissé, ${libelleMoyen(e.key)}', fcfa(e.value)),
            ],
          ]),
        ),
      );
}
