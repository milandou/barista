import 'package:flutter/material.dart';

import '../managers/commandes_manager.dart';
import '../managers/session_manager.dart';
import '../models/commande.dart';
import '../models/tableau.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_commande.dart';
import '../widgets/communs.dart';
import '../widgets/graphique.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';
import 'commandes.dart';
import 'detail_commande.dart';
import 'navigation_principale.dart';

class TableauScreen extends StatefulWidget {
  const TableauScreen({super.key});

  @override
  State<TableauScreen> createState() => _TableauScreenState();
}

class _TableauScreenState extends State<TableauScreen> {
  Tableau? _tableau;
  ApiException? _erreur;
  String _vues = '';

  @override
  void initState() {
    super.initState();
    CommandesManager.instance.addListener(_suivre);
    NavigationPrincipale.onglet.addListener(_revenir);
    _charger();
  }

  @override
  void dispose() {
    CommandesManager.instance.removeListener(_suivre);
    NavigationPrincipale.onglet.removeListener(_revenir);
    super.dispose();
  }

  void _revenir() {
    if (NavigationPrincipale.onglet.value == 0) _charger();
  }

  /// Les chiffres changent quand les commandes en cours changent.
  void _suivre() {
    final m = CommandesManager.instance;
    if (!m.charge) return;
    final cle = m.actives.map((c) => c.reference).join(',');
    if (_vues != cle) {
      final premier = _vues.isEmpty;
      _vues = cle;
      if (!premier || _tableau == null) _charger();
    }
  }

  Future<void> _charger() async {
    try {
      final t = await AdminApi.instance.tableau();
      if (mounted) {
        setState(() {
          _tableau = t;
          _erreur = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e);
    }
  }

  void _voir(StatutCommande? s) {
    CommandesScreen.filtre.value = s;
    CommandesScreen.segment.value = 0;
    NavigationPrincipale.onglet.value = 1;
  }

  @override
  Widget build(BuildContext context) {
    final t = _tableau;
    if (t == null) {
      return SafeArea(
          child: _erreur == null
              ? const ListeSquelette(hauteur: 150)
              : EtatErreur(
                  erreur: _erreur!,
                  onReessayer: () {
                    setState(() => _erreur = null);
                    _charger();
                  }));
    }
    return SafeArea(
      bottom: false,
      child: Colonne(
        child: RefreshIndicator(
          onRefresh: () =>
              Future.wait([_charger(), CommandesManager.instance.charger()]),
          color: AppColors.rougeVif,
          backgroundColor: AppColors.surfaceHaute,
          child: ListenableBuilder(
            listenable: CommandesManager.instance,
            builder: (context, _) {
              final m = CommandesManager.instance;
              final nouvelles = m.actives
                  .where((c) => c.statut == StatutCommande.confirmee)
                  .take(3)
                  .toList();
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    const EdgeInsets.fromLTRB(Dim.marge, 14, Dim.marge, 28),
                children: [
                  Row(children: [
                    Image.asset('assets/images/logo_barista.png',
                        height: 46, semanticLabel: 'BARISTA'),
                    const Spacer(),
                    const Etiquette('Admin', icone: AppIcone.bouclier),
                  ]),
                  const SizedBox(height: 18),
                  Text('Bonjour ${SessionManager.instance.nom}',
                      style: AppTextes.secondaire),
                  Semantics(
                      header: true,
                      child: Text(
                          m.actives.isEmpty
                              ? 'Tout est à jour'
                              : '${pluriel(m.actives.length, 'commande')} en cours',
                          style: AppTextes.ecran)),
                  const SizedBox(height: 18),
                  if (_erreur != null) const BandeauHorsLigne(),
                  Row(children: [
                    for (final (i, s) in const [
                      StatutCommande.confirmee,
                      StatutCommande.enPreparation,
                      StatutCommande.enLivraison
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                          child: _Compteur(s, m.nombre(s), () => _voir(s))),
                    ],
                  ]),
                  if (nouvelles.isNotEmpty) ...[
                    TitreSection('À préparer',
                        action: 'Tout voir',
                        onAction: () => _voir(null),
                        padding: const EdgeInsets.fromLTRB(0, 26, 0, 10)),
                    for (final c in nouvelles)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: CarteCommande(
                              key: ValueKey(c.reference),
                              commande: c,
                              avecAction: true,
                              onTap: () => ouvrirCommande(context, c))),
                  ],
                  TitreSection('Encaissé sur 7 jours',
                      sousTitre: 'Total : ${fcfa(t.totalSemaine)}',
                      padding: const EdgeInsets.fromLTRB(0, 26, 0, 12)),
                  Carte(child: GraphiqueSemaine(t.semaine)),
                  if (t.meilleurs.isNotEmpty) ...[
                    const TitreSection('Les plus vendus',
                        sousTitre: 'Sur les 30 derniers jours',
                        padding: EdgeInsets.fromLTRB(0, 26, 0, 12)),
                    Carte(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Column(children: [
                        for (final v in t.meilleurs)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(children: [
                              SizedBox.square(
                                  dimension: 44,
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Vitrine(
                                          visuel: v.visuel,
                                          image: v.image,
                                          marge: const EdgeInsets.all(4)))),
                              const SizedBox(width: 12),
                              Expanded(
                                  child:
                                      Text(v.nom, style: AppTextes.sousTitre)),
                              Text('${v.quantite}',
                                  semanticsLabel: pluriel(v.quantite, 'vendu'),
                                  style: AppTextes.titre),
                            ]),
                          ),
                      ]),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Compteur extends StatelessWidget {
  final StatutCommande statut;
  final int nombre;
  final VoidCallback onTap;
  const _Compteur(this.statut, this.nombre, this.onTap);

  @override
  Widget build(BuildContext context) {
    final (couleur, fond, icone) = EtiquetteStatut.style(statut);
    final libelle = switch (statut) {
      StatutCommande.confirmee => 'Nouvelles',
      StatutCommande.enPreparation => 'Préparation',
      _ => 'Livraison',
    };
    return Semantics(
      button: true,
      label: '$libelle, $nombre',
      excludeSemantics: true,
      onTap: onTap,
      child: Carte(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PastilleIcone(icone, couleur: couleur, fond: fond, taille: 36),
          const SizedBox(height: 12),
          Text('$nombre', style: AppTextes.ecran),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(libelle, style: AppTextes.legende)),
        ]),
      ),
    );
  }
}
