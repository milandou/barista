import 'package:flutter/material.dart';

import '../managers/catalogue_manager.dart';
import '../managers/preferences_manager.dart';
import '../models/produit.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';

class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = PreferencesManager.instance;
    Widget bascule(AppIcone i, String titre, String detail, bool v,
            void Function(bool) f) =>
        MergeSemantics(
          child: Carte(
            padding: const EdgeInsets.all(14),
            onTap: () => p.modifier(() => f(!v)),
            child: Row(children: [
              PastilleIcone(i),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titre, style: AppTextes.sousTitre),
                      const SizedBox(height: 2),
                      Text(detail, style: AppTextes.secondaire),
                    ]),
              ),
              Switch(value: v, onChanged: (x) => p.modifier(() => f(x))),
            ]),
          ),
        );
    return Scaffold(
      appBar: barreTitre(context, 'Préférences'),
      body: ListenableBuilder(
        listenable: Listenable.merge([p, CatalogueManager.instance]),
        builder: (context, _) {
          final paiements = CatalogueManager.instance.catalogue?.paiements ??
              const <MoyenPaiement>[];
          return ListView(
              padding: const EdgeInsets.fromLTRB(Dim.marge, 12, Dim.marge, 28),
              children: [
                bascule(
                    AppIcone.cloche,
                    'Alertes de suivi',
                    'Annoncer chaque étape pendant que l\'application est ouverte',
                    p.alertesSuivi,
                    (v) => p.alertesSuivi = v),
                const SizedBox(height: 10),
                bascule(
                    AppIcone.etincelle,
                    'Réduire les animations',
                    'Affichage plus sobre et plus léger',
                    p.animationsReduites,
                    (v) => p.animationsReduites = v),
                if (paiements.isNotEmpty) ...[
                  const TitreSection('Paiement habituel',
                      sousTitre: 'Présélectionné à la commande',
                      padding: EdgeInsets.fromLTRB(0, 26, 0, 12)),
                  for (final m in paiements)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Semantics(
                        inMutuallyExclusiveGroup: true,
                        checked: p.paiementPrefere == m.id,
                        child: Carte(
                          padding: const EdgeInsets.all(14),
                          onTap: () =>
                              p.modifier(() => p.paiementPrefere = m.id),
                          child: Row(children: [
                            PastilleIcone(AppIcone.nommee(m.icone,
                                defaut: AppIcone.billet)),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Text(m.nom, style: AppTextes.sousTitre)),
                            PointChoix(p.paiementPrefere == m.id),
                          ]),
                        ),
                      ),
                    ),
                ],
              ]);
        },
      ),
    );
  }
}
