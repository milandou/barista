import 'package:flutter/material.dart';

import '../managers/livraisons_manager.dart';
import '../models/commande.dart';
import '../services/livreur_api.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_livraison.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/visuel_produit.dart';

Future<void> ouvrirLivraison(BuildContext context, Commande c) =>
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetailLivraisonScreen(livraison: c)));

class DetailLivraisonScreen extends StatefulWidget {
  final Commande livraison;
  const DetailLivraisonScreen({super.key, required this.livraison});

  @override
  State<DetailLivraisonScreen> createState() => _DetailLivraisonScreenState();
}

class _DetailLivraisonScreenState extends State<DetailLivraisonScreen> {
  final _m = LivraisonsManager.instance;
  late Commande _c = widget.livraison;
  bool _envoi = false;

  /// La commande n'est plus confiée à ce livreur.
  bool _perdue = false;

  @override
  void initState() {
    super.initState();
    _m.addListener(_suivre);
  }

  @override
  void dispose() {
    _m.removeListener(_suivre);
    super.dispose();
  }

  /// Suit la liste, actualisée en continu ; si la commande en sort, demande
  /// au serveur ce qu'elle est devenue.
  void _suivre() {
    final c = _m.trouver(_c.reference);
    if (c != null) {
      setState(() => _c = c);
    } else if (_c.statut.active && !_perdue && _m.charge) {
      _actualiser();
    }
  }

  Future<void> _actualiser() async {
    try {
      final c = await LivreurApi.instance.livraison(_c.reference);
      if (mounted) setState(() => _c = c);
    } on ApiException catch (e) {
      if (mounted && e.code == 'commande_introuvable') {
        setState(() => _perdue = true);
      }
    }
  }

  Future<void> _avancer() async {
    setState(() => _envoi = true);
    final r = await avancerLivraison(context, _c);
    if (!mounted) return;
    setState(() {
      _envoi = false;
      if (r != null) _c = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final action = _perdue ? null : actionLivraison(_c);
    final a = _c.adresse;
    return Scaffold(
      appBar: barreTitre(context, _c.reference),
      body: Colonne(
        child: RefreshIndicator(
          onRefresh: _actualiser,
          color: AppColors.rougeVif,
          backgroundColor: AppColors.surfaceHaute,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 28),
            children: [
              _perdue ? const _Perdue() : _Etat(_c),
              const SizedBox(height: 14),
              _Montant(_c),
              if (!_perdue) ...[
                const SizedBox(height: 14),
                Carte(
                  child: Column(children: [
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PastilleIcone(AppIcone.position),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(a.libelle, style: AppTextes.legende),
                                Text(a.quartier, style: AppTextes.sousTitre),
                                if (a.detail.isNotEmpty)
                                  Text(a.detail, style: AppTextes.corps),
                              ])),
                        ]),
                    if (_c.statut.active) ...[
                      const SizedBox(height: 14),
                      BoutonSecondaire('Itinéraire',
                          icone: AppIcone.position,
                          onPressed: () => ouvrirItineraire(context, a)),
                    ],
                    const Divider(height: 28),
                    _contact('Client', _c.client.nom, a.telephone),
                    if (_c.client.telephone != a.telephone) ...[
                      const SizedBox(height: 14),
                      _contact('Autre numéro du client', _c.client.telephone,
                          _c.client.telephone),
                    ],
                    if (_c.note.isNotEmpty) ...[
                      const Divider(height: 28),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const PastilleIcone(AppIcone.info,
                                couleur: AppColors.attente,
                                fond: AppColors.attenteFond),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  const Text('Message du client',
                                      style: AppTextes.legende),
                                  Text(_c.note, style: AppTextes.corps),
                                ])),
                          ]),
                    ],
                  ]),
                ),
              ],
              TitreSection('À remettre',
                  sousTitre: pluriel(_c.nombreArticles, 'article'),
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 10)),
              Carte(
                child: Column(children: [
                  for (final (i, l) in _c.lignes.indexed) ...[
                    if (i > 0) const Divider(height: 24),
                    Row(children: [
                      SizedBox.square(
                          dimension: 52,
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Vitrine(
                                  visuel: l.visuel,
                                  image: l.image,
                                  marge: const EdgeInsets.all(4)))),
                      const SizedBox(width: 14),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(l.nom, style: AppTextes.sousTitre),
                            Text('${l.format} · ${l.volume}',
                                style: AppTextes.secondaire),
                          ])),
                      const SizedBox(width: 10),
                      Text('× ${l.quantite}', style: AppTextes.titre),
                    ]),
                  ],
                ]),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: action == null
          ? null
          : BarreBasse(
              child: BoutonPrincipal(action.$1,
                  icone: action.$2, chargement: _envoi, onPressed: _avancer)),
    );
  }

  Widget _contact(String role, String nom, String telephone) => Row(children: [
        const PastilleIcone(AppIcone.profil),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(role, style: AppTextes.legende),
          Text(nom, style: AppTextes.sousTitre),
          if (telephone.isNotEmpty && telephone != nom)
            Text(telephone, style: AppTextes.secondaire),
        ])),
        if (telephone.isNotEmpty)
          BoutonIcone(AppIcone.telephone,
              label: 'Appeler le $telephone',
              fond: AppColors.rouge,
              onPressed: () => appelerClient(context, telephone)),
      ]);
}

/// Ce que le livreur doit recevoir du client.
class _Montant extends StatelessWidget {
  final Commande c;
  const _Montant(this.c);

  @override
  Widget build(BuildContext context) => Carte(
        child: Row(children: [
          PastilleIcone(
              c.paiement == 'mobile_money' ? AppIcone.mobile : AppIcone.billet,
              couleur: AppColors.succes,
              fond: AppColors.succesFond),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                    switch (c.statut) {
                      StatutCommande.livree => 'Encaissé',
                      StatutCommande.annulee => 'Montant de la commande',
                      _ => 'À encaisser',
                    },
                    style: AppTextes.legende),
                Text(fcfa(c.total), style: AppTextes.titre),
                Text(c.libellePaiement, style: AppTextes.secondaire),
              ])),
        ]),
      );
}

class _Etat extends StatelessWidget {
  final Commande c;
  const _Etat(this.c);

  String get _detail => switch (c.statut) {
        StatutCommande.confirmee =>
          'La boutique ne l\'a pas encore préparée. Attendez son signal.',
        StatutCommande.enPreparation =>
          'Vérifiez les articles avant de quitter la boutique.',
        StatutCommande.enLivraison =>
          'Demandez au client son code à 6 chiffres pour terminer.',
        StatutCommande.livree =>
          'Remise confirmée ${depuis(c.evenements[StatutCommande.livree] ?? c.date)}.',
        StatutCommande.annulee =>
          'Commande annulée. Rapportez les articles si vous les avez.',
      };

  @override
  Widget build(BuildContext context) {
    final (couleur, fond, icone) = EtiquetteStatut.style(c.statut);
    return _bloc(icone, couleur, fond, c.statut.libelle, _detail);
  }
}

class _Perdue extends StatelessWidget {
  const _Perdue();

  @override
  Widget build(BuildContext context) => _bloc(
      AppIcone.alerte,
      AppColors.attente,
      AppColors.attenteFond,
      'Plus à livrer',
      'La boutique a confié cette commande à un autre livreur.');
}

Widget _bloc(AppIcone icone, Color couleur, Color fond, String titre,
        String detail) =>
    Carte(
      child: Row(children: [
        PastilleIcone(icone, couleur: couleur, fond: fond, taille: 52),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titre, style: AppTextes.titre.copyWith(color: couleur)),
          const SizedBox(height: 2),
          Text(detail, style: AppTextes.secondaire),
        ])),
      ]),
    );
