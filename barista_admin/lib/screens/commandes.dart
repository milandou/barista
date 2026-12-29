import 'package:flutter/material.dart';

import '../managers/commandes_manager.dart';
import '../models/commande.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_commande.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/liste_paginee.dart';
import 'detail_commande.dart';

class CommandesScreen extends StatefulWidget {
  const CommandesScreen({super.key});

  /// Étape affichée dans « À traiter » ; `null` : toutes.
  static final ValueNotifier<StatutCommande?> filtre = ValueNotifier(null);

  /// 0 : à traiter, 1 : terminées.
  static final ValueNotifier<int> segment = ValueNotifier(0);

  @override
  State<CommandesScreen> createState() => _CommandesScreenState();
}

class _CommandesScreenState extends State<CommandesScreen> {
  String _recherche = '';

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: CommandesScreen.segment,
      builder: (context, segment, _) => _corps(segment));

  Widget _corps(int segment) => SafeArea(
        bottom: false,
        child: Colonne(
          child: Column(children: [
            const EnTete('Commandes'),
            Segments(
                libelles: const ['À traiter', 'Terminées'],
                actif: segment,
                onChange: (i) => CommandesScreen.segment.value = i),
            const SizedBox(height: 12),
            if (segment == 0)
              const Expanded(child: _ATraiter())
            else ...[
              ChampRecherche(
                  hint: 'Référence, nom ou téléphone',
                  onChange: (v) => setState(() => _recherche = v)),
              const SizedBox(height: 8),
              Expanded(
                child: ListePaginee<Commande>(
                  key: ValueKey(_recherche),
                  charger: (page) => AdminApi.instance.commandes(
                      statut: 'terminees', recherche: _recherche, page: page),
                  vide: EtatVide(
                      icone: AppIcone.commande,
                      titre: _recherche.isEmpty
                          ? 'Aucune commande terminée'
                          : 'Aucun résultat',
                      texte: _recherche.isEmpty
                          ? 'Les commandes livrées ou annulées apparaîtront ici.'
                          : 'Vérifiez la référence, le nom ou le numéro.'),
                  element: (context, c, _) => CarteCommande(
                      commande: c, onTap: () => ouvrirCommande(context, c)),
                ),
              ),
            ],
          ]),
        ),
      );
}

class _ATraiter extends StatelessWidget {
  const _ATraiter();

  @override
  Widget build(BuildContext context) {
    final m = CommandesManager.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([m, CommandesScreen.filtre]),
      builder: (context, _) {
        if (!m.charge) {
          return m.erreur == null
              ? const ListeSquelette(hauteur: 170)
              : EtatErreur(erreur: m.erreur!, onReessayer: m.charger);
        }
        final filtre = CommandesScreen.filtre.value;
        final l = filtre == null
            ? m.actives
            : m.actives.where((c) => c.statut == filtre).toList();
        Widget puce(String texte, StatutCommande? s, int n) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Puce('$texte ($n)',
                active: filtre == s,
                onTap: () => CommandesScreen.filtre.value = s));
        return Column(children: [
          if (m.erreur != null) const BandeauHorsLigne(),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Dim.marge),
              child: Row(children: [
                puce('Toutes', null, m.actives.length),
                puce('Nouvelles', StatutCommande.confirmee,
                    m.nombre(StatutCommande.confirmee)),
                puce('En préparation', StatutCommande.enPreparation,
                    m.nombre(StatutCommande.enPreparation)),
                puce('En livraison', StatutCommande.enLivraison,
                    m.nombre(StatutCommande.enLivraison)),
              ]),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: m.charger,
              color: AppColors.rougeVif,
              backgroundColor: AppColors.surfaceHaute,
              child: l.isEmpty
                  ? const PleinEcran(
                      child: EtatVide(
                          icone: AppIcone.cocheCercle,
                          titre: 'Rien à traiter ici',
                          texte:
                              'Les nouvelles commandes arrivent toutes seules sur cet écran.'))
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                          Dim.marge, 8, Dim.marge, 24),
                      itemCount: l.length,
                      separatorBuilder: (context, i) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, i) => CarteCommande(
                          key: ValueKey(l[i].reference),
                          commande: l[i],
                          avecAction: true,
                          onTap: () => ouvrirCommande(context, l[i])),
                    ),
            ),
          ),
        ]);
      },
    );
  }
}
