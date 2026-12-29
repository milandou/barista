import 'package:flutter/material.dart';

import '../managers/livreurs_manager.dart';
import '../models/compte.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/liste_paginee.dart';
import 'client.dart';
import 'livreur.dart';
import 'navigation_principale.dart';

class ComptesScreen extends StatefulWidget {
  const ComptesScreen({super.key});

  @override
  State<ComptesScreen> createState() => _ComptesScreenState();
}

class _ComptesScreenState extends State<ComptesScreen> {
  int _segment = 0;
  String _recherche = '';

  @override
  void initState() {
    super.initState();
    NavigationPrincipale.onglet.addListener(_revenir);
    LivreursManager.instance.charger();
  }

  @override
  void dispose() {
    NavigationPrincipale.onglet.removeListener(_revenir);
    super.dispose();
  }

  /// Les livraisons en cours changent souvent : relues à chaque passage.
  void _revenir() {
    if (NavigationPrincipale.onglet.value == 3) {
      LivreursManager.instance.charger();
    }
  }

  void _ouvrirLivreur([Livreur? l]) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => LivreurScreen(livreur: l)));

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Colonne(
          child: Column(children: [
            EnTete('Comptes', actions: [
              if (_segment == 0)
                BoutonIcone(AppIcone.plus,
                    label: 'Ajouter un livreur',
                    fond: AppColors.rouge,
                    onPressed: _ouvrirLivreur),
            ]),
            Segments(
                libelles: const ['Livreurs', 'Clients'],
                actif: _segment,
                onChange: (i) => setState(() => _segment = i)),
            const SizedBox(height: 12),
            if (_segment == 0)
              Expanded(child: _livreurs())
            else ...[
              ChampRecherche(
                  hint: 'Nom ou téléphone',
                  onChange: (v) => setState(() => _recherche = v)),
              const SizedBox(height: 8),
              Expanded(
                child: ListePaginee<Client>(
                  key: ValueKey(_recherche),
                  charger: (page) => AdminApi.instance
                      .clients(recherche: _recherche, page: page),
                  vide: EtatVide(
                      icone: AppIcone.personnes,
                      titre: _recherche.isEmpty
                          ? 'Aucun client'
                          : 'Aucun résultat',
                      texte: _recherche.isEmpty
                          ? 'Les clients inscrits dans l\'application apparaîtront ici.'
                          : 'Vérifiez le nom ou le numéro.'),
                  element: (context, c, recharger) => _CarteCompte(
                      nom: c.nom,
                      detail: c.telephone,
                      info:
                          '${pluriel(c.commandes, 'commande')} · ${fcfa(c.depense)}',
                      actif: c.actif,
                      onTap: () async {
                        final change = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                                builder: (_) => ClientScreen(client: c)));
                        if (change == true) recharger();
                      }),
                ),
              ),
            ],
          ]),
        ),
      );

  Widget _livreurs() {
    final m = LivreursManager.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        if (!m.charge) {
          return m.erreur == null
              ? const ListeSquelette(hauteur: 84)
              : EtatErreur(erreur: m.erreur!, onReessayer: m.charger);
        }
        return RefreshIndicator(
          onRefresh: m.charger,
          color: AppColors.rougeVif,
          backgroundColor: AppColors.surfaceHaute,
          child: m.livreurs.isEmpty
              ? PleinEcran(
                  child: EtatVide(
                      icone: AppIcone.livraison,
                      titre: 'Aucun livreur',
                      texte:
                          'Créez le compte d\'un livreur pour lui confier des commandes.',
                      action: 'Ajouter un livreur',
                      onAction: _ouvrirLivreur))
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding:
                      const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 24),
                  itemCount: m.livreurs.length,
                  separatorBuilder: (context, i) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final l = m.livreurs[i];
                    return _CarteCompte(
                        nom: l.nom,
                        detail: l.telephone,
                        info: l.enCours > 0
                            ? '${l.enCours} en cours · ${pluriel(l.livrees, 'livraison')}'
                            : pluriel(l.livrees, 'livraison'),
                        actif: l.actif,
                        onTap: () => _ouvrirLivreur(l));
                  },
                ),
        );
      },
    );
  }
}

class _CarteCompte extends StatelessWidget {
  final String nom;
  final String detail;
  final String info;
  final bool actif;
  final VoidCallback onTap;
  const _CarteCompte(
      {required this.nom,
      required this.detail,
      required this.info,
      required this.actif,
      required this.onTap});

  @override
  Widget build(BuildContext context) => Carte(
        onTap: onTap,
        child: Row(children: [
          Avatar(nom),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextes.sousTitre),
              Text(detail, style: AppTextes.secondaire),
              Text(info, style: AppTextes.legende),
            ]),
          ),
          if (!actif)
            const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Etiquette('Désactivé',
                    couleur: AppColors.attente, fond: AppColors.attenteFond)),
          const SizedBox(width: 8),
          const Icone(AppIcone.chevronDroite,
              taille: 18, couleur: AppColors.grisTexte),
        ]),
      );
}
